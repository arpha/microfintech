const functions = require("firebase-functions");
const admin = require("firebase-admin");
const crypto = require("crypto");

admin.initializeApp();
const db = admin.firestore();

/**
 * Scheduled function to auto-generate monthly contributions
 * Runs on the 1st of every month at 00:05 (midnight + 5 mins for safety)
 * 
 * Cron: "5 0 1 * *" = At 00:05 on day 1 of every month
 */
exports.generateScheduledContributions = functions
  .region("asia-southeast1") // Jakarta region
  .pubsub.schedule("5 0 * * *") // Runs every day at 00:05
  .timeZone("Asia/Jakarta")
  .onRun(async (context) => {
    console.log("Starting scheduled contribution generation...");

    const now = new Date();
    // Convert to Jakarta time for accurate date checking
    const jakartaTime = new Date(now.toLocaleString("en-US", { timeZone: "Asia/Jakarta" }));

    const year = jakartaTime.getFullYear();
    const month = jakartaTime.getMonth() + 1; // 1-12
    const date = jakartaTime.getDate(); // 1-31
    const day = jakartaTime.getDay(); // 0 (Sun) - 6 (Sat)

    // JS getDay(): 0=Sun, 1=Mon, ..., 6=Sat
    // We want 1=Mon, ..., 7=Sun for easier config mapping
    const currentDayOfWeek = day === 0 ? 7 : day;

    try {
      // Get all tenants
      const tenantsSnapshot = await db.collection("tenants").get();

      let totalGenerated = 0;

      for (const tenantDoc of tenantsSnapshot.docs) {
        const tenant = tenantDoc.data();
        const tenantId = tenantDoc.id;
        const config = tenant.config || {};

        const frequency = config.contributionFrequency || 'monthly';
        let shouldGenerate = false;
        let periodDate;
        let dueDate;

        console.log(`Checking tenant: ${tenant.name} (${frequency})`);

        if (frequency === 'weekly') {
          // Weekly: Check if today is the start day (default Monday=1)
          // Default weekly start is Monday
          const startDay = 1;
          if (currentDayOfWeek === startDay) {
            shouldGenerate = true;
            // Period is today
            periodDate = new Date(year, month - 1, date);
            // Due date is + contributionDueDay (default 7 days)
            const dueDays = config.contributionDueDay || 7;
            dueDate = new Date(year, month - 1, date + dueDays);
          }
        } else if (frequency === 'monthly') {
          // Monthly: Check if today is day 1
          if (date === 1) {
            shouldGenerate = true;
            periodDate = new Date(year, month - 1, 1);
            const dueDay = config.contributionDueDay || 10;
            dueDate = new Date(year, month - 1, dueDay);
          }
        } else if (frequency === 'yearly') {
          // Yearly: Check if today is Jan 1st
          if (month === 1 && date === 1) {
            shouldGenerate = true;
            periodDate = new Date(year, 0, 1);
            const dueMonth = config.contributionDueMonth || 1;
            const dueDay = config.contributionDueDay || 10;
            dueDate = new Date(year, dueMonth - 1, dueDay);
          }
        }

        if (!shouldGenerate) {
          continue;
        }

        console.log(`Processing tenant: ${tenant.name || tenantId} for ${frequency} generation`);

        // Get all active members
        const membersSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("members")
          .where("isActive", "==", true)
          .get();

        // Get existing contributions for this period to avoid duplicates
        const existingSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("contributions")
          .where("periodDate", "==", admin.firestore.Timestamp.fromDate(periodDate))
          .get();

        const existingMemberIds = new Set(
          existingSnapshot.docs.map((doc) => doc.data().memberId)
        );

        // Get next unique code
        let uniqueCodeCounter = config.uniqueCodeCounter || 0;

        for (const memberDoc of membersSnapshot.docs) {
          const member = memberDoc.data();
          const memberId = memberDoc.id;

          // Skip if already has contribution for this period
          if (existingMemberIds.has(memberId)) {
            continue;
          }

          // Check if member joined before this period
          const joinedAt = member.joinedAt?.toDate() || new Date(0);
          if (joinedAt >= periodDate) {
            continue; // Member joined this period or later, skip
          }

          // Increment unique code
          uniqueCodeCounter++;

          // Create contribution
          const contribution = {
            memberId: memberId,
            memberName: member.name || "",
            tenantId: tenantId,
            amount: member.customContributionAmount || config.contributionAmount || 0,
            penaltyAmount: null,
            periodDate: admin.firestore.Timestamp.fromDate(periodDate),
            dueDate: admin.firestore.Timestamp.fromDate(dueDate),
            paidAt: null,
            status: "pending",
            notes: null,
            uniqueCode: 0, // Eliminated as requested
            paymentProofUrl: null,
            submittedAt: null,
            verifiedBy: null,
            rejectReason: null,
          };

          await db
            .collection("tenants")
            .doc(tenantId)
            .collection("contributions")
            .add(contribution);

          totalGenerated++;
        }

        // Update unique code counter in tenant config
        await db.collection("tenants").doc(tenantId).update({
          "config.uniqueCodeCounter": uniqueCodeCounter,
        });

        // Send Batch Notification for New Bills
        // We will query users linked to the members we just generated for
        // This might be expensive if thousands of members, but acceptable for this scale.
        // Optimization: Get ALL users in tenant once, then match by linkedUserId in memory.
        if (totalGenerated > 0) {
          const usersSnapshot = await db.collection("tenants").doc(tenantId).collection("users").get();
          const userMap = {}; // mapping memberId -> fcmToken

          usersSnapshot.forEach(doc => {
            const u = doc.data();
            if (u.linkedMemberId && u.fcmToken) {
              userMap[u.linkedMemberId] = u.fcmToken;
            }
          });

          const tokensToSend = [];
          // We re-iterate membersSnapshot or store the ones we generated for
          // Simplified: We just iterate the membersSnapshot we already have, 
          // and if we generated (which we tracked roughly), we send.
          // Actually, we tracked 'shouldGenerate' at tenant level, and looped members.
          // Let's filter membersSnapshot again or just blindly try to match.

          for (const memberDoc of membersSnapshot.docs) {
            const mId = memberDoc.id;
            // Only send if we *likely* generated a bill (active member)
            // Ideally we should track exactly which members got a bill in the loop above
            // But for now, if tenant generated, all active members likely got one (unless joinedAt check failed)

            if (userMap[mId]) {
              tokensToSend.push(userMap[mId]);
            }
          }

          if (tokensToSend.length > 0) {
            // Split into chunks of 500 if needed (FCM limit), but for now assume <500
            const message = {
              tokens: tokensToSend,
              notification: {
                title: "📅 Tagihan Baru",
                body: "Tagihan iuran periode baru telah terbit. Silakan cek aplikasi.",
              },
              data: {
                type: "contribution_list",
                tenantId: tenantId,
              }
            };

            try {
              const response = await admin.messaging().sendEachForMulticast(message);
              console.log(`Sent bill notifications: ${response.successCount} success.`);
            } catch (err) {
              console.error("Failed to send bill notifications:", err);
            }
          }
        }

        console.log(`Tenant ${tenantId}: processed ${membersSnapshot.size} members`);
      }

      console.log(`Scheduled contribution generation complete. Total generated: ${totalGenerated}`);
      return null;
    } catch (error) {
      console.error("Error generating contributions:", error);
      throw error;
    }
  });

/**
 * HTTP trigger for manual testing (can be removed in production)
 */
exports.manualGenerateContributions = functions
  .region("asia-southeast1")
  .https.onRequest(async (req, res) => {
    // Only allow POST requests
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    // Simple API key check (set in Firebase environment)
    const apiKey = req.headers["x-api-key"];
    if (apiKey !== functions.config().app?.api_key) {
      res.status(401).send("Unauthorized");
      return;
    }

    try {
      // Call the same logic as scheduled function
      await exports.generateScheduledContributions.run();
      res.status(200).send("Contributions generated successfully");
    } catch (error) {
      console.error("Manual generation error:", error);
      res.status(500).send(`Error: ${error.message}`);
    }
  });

/**
 * Trigger notification when an emergency alert is created
 */
exports.onEmergencyAlert = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/emergency_alerts/{alertId}")
  .onCreate(async (snap, context) => {
    const alert = snap.data();
    const { tenantId } = context.params;

    console.log(`New emergency alert in tenant ${tenantId} from ${alert.senderName}`);

    try {
      // Get all users in the tenant
      const usersSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .get();

      const tokens = [];

      usersSnapshot.forEach((doc) => {
        const userData = doc.data();
        // Don't send notification to the sender
        if (userData.fcmToken && doc.id !== alert.senderId) {
          tokens.push(userData.fcmToken);
        }
      });

      if (tokens.length === 0) {
        console.log("No device tokens found to send notification");
        return null;
      }

      // Prepare notification payload
      // Use DATA-ONLY message to force background handling on Flutter
      const payload = {
        tokens: tokens,
        data: {
          type: "emergency",
          alertId: snap.id,
          tenantId: tenantId,
          senderName: alert.senderName,
          latitude: String(alert.latitude),
          longitude: String(alert.longitude),
          title: "⚠️ DARURAT!",
          body: `${alert.senderName} membutuhkan bantuan!`,
          startTime: String(Date.now()), // For checking freshness
        },
        android: {
          priority: "high",
          ttl: 0, // Deliver immediately or drop
        },
        apns: {
          payload: {
            aps: {
              contentAvailable: true, // For iOS background fetch
              alert: {
                title: "⚠️ DARURAT!",
                body: `${alert.senderName} membutuhkan bantuan!`,
              },
            },
          },
        },
      };

      // Send multicast message
      const response = await admin.messaging().sendEachForMulticast(payload);
      console.log(`Notifications sent: ${response.successCount} success, ${response.failureCount} failed`);

      return null;
    } catch (error) {
      console.error("Error sending emergency notifications:", error);
      return null;
    }
  });

/**
 * Trigger: Contribution Update (Payment Status)
 * - Submitted -> Notify Admin/Bendahara
 * - Paid/Rejected -> Notify Member
 */
exports.onContributionUpdate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/contributions/{contributionId}")
  .onUpdate(async (change, context) => {
    const newData = change.after.data();
    const oldData = change.before.data();
    const { tenantId } = context.params;

    const statusChanged = newData.status !== oldData.status;

    if (!statusChanged) return null;

    try {
      const messages = [];

      // 1. Payment Submitted -> Notify Admin & Bendahara
      if (newData.status === "submitted") {
        console.log(`Payment submitted by ${newData.memberName}. Notifying Admins...`);

        const adminsSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("users")
          .where("role", "in", ["admin", "bendahara", "ketua"]) // Notify all leaders
          .get();

        const tokens = [];
        adminsSnapshot.forEach((doc) => {
          const user = doc.data();
          if (user.fcmToken) tokens.push(user.fcmToken);
        });

        if (tokens.length > 0) {
          // Send to each token (Multicast)
          messages.push({
            tokens: tokens,
            notification: {
              title: "💰 Pembayaran Masuk",
              body: `${newData.memberName} telah membayar iuran. Harap verifikasi.`,
            },
            data: {
              type: "payment_validation", // Handle navigation in Flutter
              tenantId: tenantId,
            },
          });
        }
      }

      // 2. Payment Verified/Rejected -> Notify Member
      if (["paid", "rejected"].includes(newData.status)) {
        console.log(`Payment status ${newData.status} for ${newData.memberName}. Notifying user...`);

        // Find the user linked to this member
        const memberDoc = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("members")
          .doc(newData.memberId)
          .get();

        if (memberDoc.exists) {
          const memberData = memberDoc.data();
          if (memberData.linkedUserId) {
            const userDoc = await db
              .collection("tenants")
              .doc(tenantId)
              .collection("users")
              .doc(memberData.linkedUserId)
              .get();

            if (userDoc.exists) {
              const user = userDoc.data();
              if (user.fcmToken) {
                const isPaid = newData.status === "paid";
                messages.push({
                  token: user.fcmToken,
                  notification: {
                    title: isPaid ? "✅ Pembayaran Diterima" : "❌ Pembayaran Ditolak",
                    body: isPaid
                      ? "Terima kasih! Iuran Anda telah diverifikasi."
                      : `Maaf, pembayaran ditolak. Alasan: ${newData.rejectReason || '-'}`,
                  },
                  data: {
                    type: "contribution_detail",
                    tenantId: tenantId,
                  },
                });
              }
            }
          }
        }
      }

      // Execute sends
      if (messages.length > 0) {
        await Promise.all(messages.map(msg => {
          if (msg.tokens) return admin.messaging().sendEachForMulticast(msg);
          return admin.messaging().send(msg);
        }));
        console.log(`Sent ${messages.length} notification batches.`);
      }

      return null;
    } catch (error) {
      console.error("Error in onContributionUpdate:", error);
      return null;
    }
  });

/**
 * Trigger: User Write (New Member or Role Change)
 */
exports.onUserWrite = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/users/{userId}")
  .onWrite(async (change, context) => {
    // Handle Delete
    if (!change.after.exists) return null;

    const newData = change.after.data();
    const oldData = change.before ? change.before.data() : {};
    const { tenantId } = context.params;

    // Only continue if it's an update or create
    if (!newData) return null;

    try {
      // 1. New Member Waiting Approval (Status changed to 'pending' OR Created with 'pending')
      const isNewPending = newData.status === "pending" && (oldData.status !== "pending");

      if (isNewPending) {
        console.log(`New pending user: ${newData.name}. Notifying Admins...`);
        const adminsSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("users")
          .where("role", "in", ["admin", "ketua"])
          .get();

        const tokens = [];
        adminsSnapshot.forEach((doc) => {
          const user = doc.data();
          if (user.fcmToken) tokens.push(user.fcmToken);
        });

        if (tokens.length > 0) {
          await admin.messaging().sendEachForMulticast({
            tokens: tokens,
            notification: {
              title: "👤 Anggota Baru",
              body: `${newData.name} meminta bergabung ke paguyuban.`,
            },
            data: {
              type: "member_validation",
              tenantId: tenantId,
            },
          });
        }
      }

      // 2. Role Changed
      if (oldData.role && newData.role && oldData.role !== newData.role) {
        // Notify the user themselves
        if (newData.fcmToken) {
          await admin.messaging().send({
            token: newData.fcmToken,
            notification: {
              title: "🎉 Perubahan Jabatan",
              body: `Role Anda telah diubah menjadi: ${newData.role.toUpperCase()}`,
            },
            data: {
              type: "profile",
              tenantId: tenantId,
            },
          });
          console.log(`Notified ${newData.name} of role change to ${newData.role}`);
        }
      }

      return null;
    } catch (e) {
      console.error("Error in onUserWrite:", e);
      return null;
    }
  });

/**
 * Trigger: Broadcast Created (Announcement)
 */
exports.onBroadcastCreate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/broadcasts/{broadcastId}")
  .onCreate(async (snap, context) => {
    const broadcast = snap.data();
    const { tenantId } = context.params;

    console.log(`New broadcast in tenant ${tenantId}: ${broadcast.title}`);

    try {
      // 1. Determine Target Audience
      let query = db.collection("tenants").doc(tenantId).collection("users");

      // Filter by role if specified and not 'all'
      if (broadcast.targetRole && broadcast.targetRole !== 'all') {
        query = query.where("role", "==", broadcast.targetRole);
      }

      const usersSnapshot = await query.get();

      // 2. Collect Tokens
      const tokens = [];
      usersSnapshot.forEach((doc) => {
        const user = doc.data();
        // Don't send to sender? Maybe sender wants to verify receipt too. 
        // Let's send to everyone including sender for confirmation.
        if (user.fcmToken) {
          tokens.push(user.fcmToken);
        }
      });

      if (tokens.length === 0) {
        console.log("No users found to broadcast to.");
        return null;
      }

      console.log(`Sending broadcast to ${tokens.length} users.`);

      // 3. Send Notification
      // We'll split into batches of 500 automatically by sendEachForMulticast in theory,
      // but if > 500 we should technically handle it.
      // Firebase Admin SDK handles up to 500 per call. 
      // For now assume < 500 users.

      const message = {
        tokens: tokens,
        notification: {
          title: `📢 ${broadcast.title}`,
          body: broadcast.body,
        },
        data: {
          type: "broadcast",
          broadcastId: snap.id,
          tenantId: tenantId,
          attachmentUrl: broadcast.attachmentUrl || "",
          attachmentType: broadcast.attachmentType || "",
        },
        android: {
          priority: "high",
        }
      };

      // If image is present, add to notification payload for rich notification
      if (broadcast.attachmentType === 'image' && broadcast.attachmentUrl) {
        message.android.notification = {
          imageUrl: broadcast.attachmentUrl
        };
        message.apns = {
          payload: {
            aps: {
              "mutable-content": 1
            }
          },
          fcm_options: {
            image: broadcast.attachmentUrl
          }
        };
      }

      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(`Broadcast sent: ${response.successCount} success, ${response.failureCount} failed.`);

      return null;
    } catch (error) {
      console.error("Error sending broadcast:", error);
      return null;
    }
  });

/**
 * Trigger: Scheduled Daily Billing Reminder (08:00 WIB)
 * Sends WhatsApp reminders via Fontee for pending contributions.
 */
exports.scheduledBillingReminder = functions
  .region("asia-southeast1")
  .pubsub.schedule("0 8 * * *") // Daily at 08:00
  .timeZone("Asia/Jakarta")
  .onRun(async (context) => {
    const axios = require("axios");
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    // CENTRALIZED TOKEN
    // TODO: Ganti dengan Token Fontee Asli Anda
    const FONTEE_TOKEN = "AaMNps8GNXm4eEwciem9";

    console.log("Starting scheduled billing reminder...");

    try {
      // 1. Get Active Tenants
      const tenantsSnap = await db.collection("tenants").get();

      for (const tenantDoc of tenantsSnap.docs) {
        const tenantId = tenantDoc.id;
        const tenantData = tenantDoc.data();
        const config = tenantData.config || {};

        // No longer skipping based on tenant config token

        // 2. Get Pending Contributions
        const pendingSnap = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("contributions")
          .where("status", "==", "pending")
          .get();

        if (pendingSnap.empty) continue;

        // 3. Group by Member
        const memberBills = {}; // { memberId: [contributions] }

        pendingSnap.forEach((doc) => {
          const data = doc.data();
          // Safety: ensure data exists
          if (!data.memberId) return;

          if (!memberBills[data.memberId]) {
            memberBills[data.memberId] = [];
          }
          memberBills[data.memberId].push({
            id: doc.id,
            ...data,
            dueDate: data.dueDate ? data.dueDate.toDate() : null,
            periodDate: data.periodDate ? data.periodDate.toDate() : null,
            totalAmount: (data.amount || 0) + (data.penaltyAmount || 0) + (data.uniqueCode || 0)
          });
        });

        // 4. Process Each Member
        for (const memberId of Object.keys(memberBills)) {
          const bills = memberBills[memberId];

          // Check if any bill matches the schedule (H, H+7, H+30 monthly)
          const shouldNotify = bills.some(bill => {
            if (!bill.dueDate) return false;

            const diffTime = today - bill.dueDate;
            const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

            // Logic:
            // diffDays == 0  -> Hari H
            // diffDays == 7  -> H+7
            // diffDays > 0 && diffDays % 30 == 0 -> H+30, H+60...

            return diffDays === 0 || diffDays === 7 || (diffDays > 0 && diffDays % 30 === 0);
          });

          if (!shouldNotify) continue;

          // 5. Fetch Member Profile for Phone Number
          // Member profile usually in `tenants/{id}/users/{uid}` OR `tenants/{id}/members/{memId}`
          // Our structure: Members are in `members` collection, but phone might be in `users`?
          // Let's check `members` collection first.

          const memberDoc = await db.collection("tenants").doc(tenantId).collection("members").doc(memberId).get();
          if (!memberDoc.exists) continue;

          const memberData = memberDoc.data();
          let phone = memberData.phone;

          // If no phone in member, try looking up linked User? 
          // (Assuming memberData has phone for now as simple path)

          if (!phone) {
            console.log(`Skipping member ${memberId}: No phone number.`);
            continue;
          }

          // Format Phone (08 -> 628)
          if (phone.startsWith("0")) {
            phone = "62" + phone.substring(1);
          }

          // 6. Sort bills by periodDate (oldest first)
          bills.sort((a, b) => {
            const dateA = a.periodDate ? a.periodDate.getTime() : 0;
            const dateB = b.periodDate ? b.periodDate.getTime() : 0;
            return dateA - dateB;
          });

          // Calculate totals
          const totalNominal = bills.reduce((sum, b) => sum + (b.amount || 0) + (b.penaltyAmount || 0), 0);
          const totalUniqueCode = bills.reduce((sum, b) => sum + (b.uniqueCode || 0), 0);
          const grandTotal = totalNominal + totalUniqueCode;

          // Compose bill details with unique code
          const billDetails = bills
            .map((b, i) => {
              const nominal = (b.amount || 0) + (b.penaltyAmount || 0);
              return `${i + 1}. ${formatDate(b.periodDate)}: Rp ${formatNumber(nominal)}`;
            })
            .join("\n");

          const message = `*PENGINGAT IURAN*\n\n` +
            `Halo *${memberData.name}*,\n` +
            `Ini pesan otomatis dari *${tenantData.name}*.\n\n` +
            `Mohon selesaikan pembayaran untuk *${bills.length} Tagihan* berikut:\n` +
            `${billDetails}\n\n` +
            `────────────────\n` +
            `*TOTAL TRANSFER: Rp ${formatNumber(totalNominal)}*\n` +
            `────────────────\n\n` +
            `Transfer ke:\n` +
            `*${config.bankName || 'Bank'}*\n` +
            `No. Rek: *${config.bankAccountNo || '-'}*\n` +
            `a.n *${config.bankAccountName || '-'}*\n\n` +
            `_Mohon upload bukti transfer di aplikasi setelah melakukan pembayaran._\n\n` +
            `_Abaikan jika sudah membayar._`;

          // 7. Send via Fontee
          try {
            await axios.post(
              "https://api.fonnte.com/send",
              {
                target: phone,
                message: message,
              },
              {
                headers: {
                  Authorization: FONTEE_TOKEN,
                },
              }
            );
            console.log(`WhatsApp sent to ${memberData.name} (${phone})`);
          } catch (err) {
            console.error(`Failed to send WA to ${memberData.name}:`, err.message);
          }
        }
      }
      return null;
    } catch (e) {
      console.error("Error in scheduledBillingReminder:", e);
      return null;
    }
  });

/**
 * HTTPS Callable: Manual Billing Reminder (Admin-triggered)
 * Sends WhatsApp reminders via Fontee for selected members with pending bills.
 */
exports.sendBillingReminder = functions
  .region("asia-southeast1")
  .https.onCall(async (data, context) => {
    // Verify authentication
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "User must be authenticated");
    }

    const { tenantId, memberIds } = data; // memberIds is optional, if null = all pending

    if (!tenantId) {
      throw new functions.https.HttpsError("invalid-argument", "tenantId is required");
    }

    // CENTRALIZED TOKEN
    // TODO: Ganti dengan Token Fontee Asli Anda
    const FONTEE_TOKEN = "AaMNps8GNXm4eEwciem9";

    try {
      // Verify user is admin in this tenant
      const userDoc = await db.collection("tenants").doc(tenantId).collection("users").doc(context.auth.uid).get();
      if (!userDoc.exists) {
        throw new functions.https.HttpsError("permission-denied", "User not found in tenant");
      }
      const userData = userDoc.data();
      if (!["admin", "ketua", "bendahara"].includes(userData.role)) {
        throw new functions.https.HttpsError("permission-denied", "Only admin can send reminders");
      }

      // Get tenant info
      const tenantDoc = await db.collection("tenants").doc(tenantId).get();
      if (!tenantDoc.exists) {
        throw new functions.https.HttpsError("not-found", "Tenant not found");
      }
      const tenantData = tenantDoc.data();
      const config = tenantData.config || {};

      // Get pending AND rejected contributions (both are unpaid)
      const pendingSnap = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("contributions")
        .where("status", "in", ["pending", "rejected"])
        .get();

      if (pendingSnap.empty) {
        return { success: true, sentCount: 0, message: "Tidak ada tagihan belum bayar" };
      }

      // Group by member
      const memberBills = {}; // { memberId: { name, bills: [...] } }

      pendingSnap.forEach((doc) => {
        const bill = doc.data();
        if (!bill.memberId) return;

        // Filter by memberIds if provided
        if (memberIds && memberIds.length > 0 && !memberIds.includes(bill.memberId)) {
          return;
        }

        if (!memberBills[bill.memberId]) {
          memberBills[bill.memberId] = {
            name: bill.memberName,
            bills: []
          };
        }
        memberBills[bill.memberId].bills.push({
          id: doc.id,
          ...bill,
          dueDate: bill.dueDate ? bill.dueDate.toDate() : null,
          periodDate: bill.periodDate ? bill.periodDate.toDate() : null,
          totalAmount: (bill.amount || 0) + (bill.penaltyAmount || 0) + (bill.uniqueCode || 0)
        });
      });

      let sentCount = 0;
      let skippedNoDoc = 0;
      let skippedNoPhone = 0;
      let failedCount = 0;
      const results = []; // Store summary per member

      console.log(`Processing ${Object.keys(memberBills).length} members with bills`);

      // Process each member
      for (const memberId of Object.keys(memberBills)) {
        const { name, bills } = memberBills[memberId];

        // 5. Fetch Member Phone
        const memberDoc = await db.collection("tenants").doc(tenantId).collection("members").doc(memberId).get();
        if (!memberDoc.exists) {
          skippedNoDoc++;
          results.push(`${name}: Dokumen member tidak ditemukan`);
          continue;
        }

        const memberData = memberDoc.data();
        let rawPhone = memberData.phone;

        if (!rawPhone || rawPhone === "-" || rawPhone === "") {
          skippedNoPhone++;
          results.push(`${name}: Nomor HP kosong`);
          continue;
        }

        // IMPROVED PHONE FORMATTING
        // Strip everything except digits
        let phone = rawPhone.replace(/[^0-9]/g, '');
        if (phone.startsWith("0")) {
          phone = "62" + phone.substring(1);
        } else if (phone.startsWith("8")) {
          phone = "62" + phone;
        }
        // If it starts with 62, it's already correct.

        // 6. Sort bills by periodDate (oldest first)
        bills.sort((a, b) => {
          const dateA = a.periodDate ? a.periodDate.getTime() : 0;
          const dateB = b.periodDate ? b.periodDate.getTime() : 0;
          return dateA - dateB;
        });

        // Totals
        const totalNominal = bills.reduce((sum, b) => sum + (b.amount || 0) + (b.penaltyAmount || 0), 0);
        const totalUniqueCode = bills.reduce((sum, b) => sum + (b.uniqueCode || 0), 0);
        const grandTotal = totalNominal + totalUniqueCode;

        // Compose bill details
        const billDetails = bills
          .map((b, i) => {
            const nominal = (b.amount || 0) + (b.penaltyAmount || 0);
            return `${i + 1}. ${formatDate(b.periodDate)}: Rp ${formatNumber(nominal)}`;
          })
          .join("\n");

        const message = `*PENGINGAT IURAN*\n\n` +
          `Halo *${name}*,\n` +
          `Ini pesan dari Admin *${tenantData.name}*.\n\n` +
          `Anda memiliki *${bills.length} tagihan* yang belum lunas:\n` +
          `${billDetails}\n\n` +
          `────────────────\n` +
          `*TOTAL TRANSFER: Rp ${formatNumber(totalNominal)}*\n` +
          `────────────────\n\n` +
          `Silakan transfer ke:\n` +
          `*${config.bankName || 'Bank'}*\n` +
          `No. Rek: *${config.bankAccountNo || '-'}*\n` +
          `a.n *${config.bankAccountName || '-'}*\n\n` +
          `_Mohon upload bukti transfer di aplikasi setelah melakukan pembayaran._\n\n` +
          `_Abaikan jika sudah membayar._`;

        // 7. Send via Fonnte
        try {
          const formData = new URLSearchParams();
          formData.append('target', phone);
          formData.append('message', message);

          const controller = new AbortController();
          const timeoutId = setTimeout(() => controller.abort(), 20000);

          const response = await fetch("https://api.fonnte.com/send", {
            method: "POST",
            headers: { "Authorization": FONTEE_TOKEN },
            body: formData,
            signal: controller.signal,
          });

          clearTimeout(timeoutId);
          const responseData = await response.json();

          if (responseData && responseData.status === true) {
            sentCount++;
          } else {
            failedCount++;
            results.push(`${name}: Fonnte error (${responseData.reason || 'Token mungkin salah'})`);
            console.error(`Fonnte error for ${phone}:`, responseData);
          }
        } catch (err) {
          failedCount++;
          results.push(`${name}: Gagal koneksi (${err.message})`);
          console.error(`Failed to send WA to ${phone}:`, err.message);
        }
      }

      // 8. Final Report
      let finalMessage = `Berhasil mengirim ke ${sentCount} anggota.`;
      if (skippedNoPhone > 0) finalMessage += ` ${skippedNoPhone} dilewati (No HP kosong).`;
      if (failedCount > 0) finalMessage += ` ${failedCount} gagal terpanggil.`;
      if (results.length > 0) {
        // Provide first 3 detailed errors if any
        finalMessage += "\n\nDetail:\n" + results.slice(0, 3).join("\n");
        if (results.length > 3) finalMessage += `\n...dan ${results.length - 3} lainnya.`;
      }

      return {
        success: true,
        sentCount: sentCount,
        message: finalMessage
      };

    } catch (e) {
      console.error("Error in sendBillingReminder:", e);
      throw new functions.https.HttpsError("internal", e.message);
    }
  });

// Helper - use UTC to avoid timezone issues (periodDate is stored as UTC midnight)
function formatDate(timestamp) {
  if (!timestamp) return "-";
  const date = timestamp.toDate ? timestamp.toDate() : new Date(timestamp);
  const months = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Ags", "Sep", "Okt", "Nov", "Des"];
  // Use UTC methods to get the correct month/year regardless of server timezone
  return `${months[date.getUTCMonth()]} ${date.getUTCFullYear()}`;
}

function formatNumber(num) {
  return num.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ".");
}

// Notify member via WhatsApp when admin performs sensitive actions (Delete/Rollback)
exports.onAuditLogCreate = functions.region("asia-southeast1").firestore
  .document('tenants/{tenantId}/audit_logs/{logId}')
  .onCreate(async (snap, context) => {
    const log = snap.data();
    const tenantId = context.params.tenantId;
    const action = log.action;

    // Only notify for actions affecting members directly
    if (action !== 'deleteContribution' && action !== 'rollbackContribution') {
      return null;
    }

    try {
      // 1. Get Member Phone
      // targetId is memberId for these actions logic we implemented in Flutter
      // Ideally we should store member phone in audit log to save read, but let's fetch it
      const memberId = log.targetId; // This might be contributionId or memberId depending on implementation

      // Wait, in Flutter implementation:
      // - delete/rollback: targetId = c.memberId

      const memberDoc = await admin.firestore()
        .collection('tenants').doc(tenantId)
        .collection('members').doc(memberId)
        .get();

      if (!memberDoc.exists) {
        console.log(`Member not found: ${memberId}`);
        return null; // Silent fail
      }

      const memberData = memberDoc.data();
      const phone = memberData.phone;

      if (!phone) {
        console.log(`Member has no phone: ${memberId}`);
        return null;
      }

      // 2. Compose Message
      let message = '';
      const targetName = log.targetName || 'Tagihan Anda';
      const reason = log.reason || '-';
      const adminName = log.adminName || 'Admin';

      if (action === 'deleteContribution') {
        message = `*PEMBERITAHUAN PENTING*\n\n` +
          `Tagihan Anda untuk *${targetName}* telah *DIHAPUS* oleh Admin.\n\n` +
          `Alasan: ${reason}\n\n` +
          `Oleh: ${adminName}\n\n` +
          `Jika Anda merasa ini kesalahan, silakan hubungi pengurus.`;
      } else if (action === 'rollbackContribution') {
        message = `*STATUS TAGIHAN BERUBAH*\n\n` +
          `Verifikasi pembayaran untuk *${targetName}* telah *DIBATALKAN*.\n` +
          `Status kembali menjadi "Belum Bayar".\n\n` +
          `Alasan: ${reason}\n\n` +
          `Oleh: ${adminName}\n\n` +
          `Mohon periksa kembali pembayaran Anda.`;
      }

      // 3. Send WhatsApp via Fontee
      // Reuse token from variable or config
      const token = "GANTI_DENGAN_TOKEN_PUSAT_ANDA"; // Pastikan ini sama dengan yang lain atau pakai config

      const axios = require('axios');
      await axios.post('https://api.fontee.com/send', {
        target: phone,
        message: message,
      }, {
        headers: { Authorization: token }
      });

      console.log(`Notification sent to ${memberData.name} (${phone}) for action ${action}`);

    } catch (e) {
      console.error("Error sending notification:", e);
    }
  });

/**
 * HTTPS Callable: Send Payment Confirmation via WhatsApp
 * Called when admin/bendahara approves a payment.
 */
exports.sendPaymentConfirmation = functions
  .region("asia-southeast1")
  .https.onCall(async (data, context) => {
    // Verify authentication
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "User must be authenticated");
    }

    const { tenantId, memberName, memberPhone, periods, totalAmount, uniqueCode, approvedBy } = data;

    if (!tenantId || !memberPhone || !memberName) {
      throw new functions.https.HttpsError("invalid-argument", "tenantId, memberName, and memberPhone are required");
    }

    // CENTRALIZED TOKEN (same as sendBillingReminder)
    const FONTEE_TOKEN = "AaMNps8GNXm4eEwciem9";

    try {
      // Verify user is admin in this tenant
      const userDoc = await db.collection("tenants").doc(tenantId).collection("users").doc(context.auth.uid).get();
      if (!userDoc.exists) {
        throw new functions.https.HttpsError("permission-denied", "User not found in tenant");
      }
      const userData = userDoc.data();
      if (!["admin", "ketua", "bendahara"].includes(userData.role)) {
        throw new functions.https.HttpsError("permission-denied", "Only admin can send confirmations");
      }

      // Get tenant info
      const tenantDoc = await db.collection("tenants").doc(tenantId).get();
      const tenantData = tenantDoc.exists ? tenantDoc.data() : { name: "Paguyuban" };

      // Format phone (08 -> 628)
      let phone = memberPhone;
      if (phone.startsWith("0")) {
        phone = "62" + phone.substring(1);
      }

      // Compose period list
      const periodList = periods && periods.length > 0
        ? periods.map((p, i) => `${i + 1}. ${p}`).join("\n")
        : "Lihat detail di aplikasi";



      // Compose message
      const message = `*KONFIRMASI PEMBAYARAN* ✅\n\n` +
        `Halo *${memberName}*,\n` +
        `Pembayaran iuran Anda telah *DIVERIFIKASI* oleh ${approvedBy || 'Admin'} dari *${tenantData.name}*.\n\n` +
        `📋 *Periode:*\n${periodList}\n\n` +
        `💰 *Total: Rp ${formatNumber(totalAmount || 0)}*\n\n` +
        `────────────────\n` +
        `Terima kasih atas pembayaran Anda! 🙏`;

      // Send via Fonnte using native fetch
      console.log(`Sending payment confirmation to ${memberName} (${phone})...`);

      const formData = new URLSearchParams();
      formData.append('target', phone);
      formData.append('message', message);

      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 25000);

      const response = await fetch("https://api.fonnte.com/send", {
        method: "POST",
        headers: {
          "Authorization": FONTEE_TOKEN,
        },
        body: formData,
        signal: controller.signal,
      });

      clearTimeout(timeoutId);

      const responseData = await response.json();
      console.log(`Fonnte response for payment confirmation:`, JSON.stringify(responseData));

      if (responseData && responseData.status === true) {
        return {
          success: true,
          message: `Konfirmasi terkirim ke ${memberName}`,
        };
      } else {
        console.error(`Fonnte returned error:`, JSON.stringify(responseData));
        return {
          success: false,
          message: `Gagal mengirim konfirmasi: ${responseData.reason || 'Unknown error'}`,
        };
      }

    } catch (e) {
      if (e.name === 'AbortError') {
        console.error(`Request timeout after 25 seconds`);
        return { success: false, message: "Request timeout" };
      }
      console.error("Error in sendPaymentConfirmation:", e);
      throw new functions.https.HttpsError("internal", e.message);
    }
  });

/**
 * HTTPS Callable: Send Payment Rejection via WhatsApp
 * Called when admin/bendahara rejects a payment.
 */
exports.sendPaymentRejection = functions
  .region("asia-southeast1")
  .https.onCall(async (data, context) => {
    // Verify authentication
    if (!context.auth) {
      throw new functions.https.HttpsError("unauthenticated", "User must be authenticated");
    }

    const { tenantId, memberName, memberPhone, periods, totalAmount, uniqueCode, rejectionReason, rejectedBy } = data;

    if (!tenantId || !memberPhone || !memberName) {
      throw new functions.https.HttpsError("invalid-argument", "tenantId, memberName, and memberPhone are required");
    }

    // CENTRALIZED TOKEN (same as sendBillingReminder)
    const FONTEE_TOKEN = "AaMNps8GNXm4eEwciem9";

    try {
      // Verify user is admin in this tenant
      const userDoc = await db.collection("tenants").doc(tenantId).collection("users").doc(context.auth.uid).get();
      if (!userDoc.exists) {
        throw new functions.https.HttpsError("permission-denied", "User not found in tenant");
      }
      const userData = userDoc.data();
      if (!["admin", "ketua", "bendahara"].includes(userData.role)) {
        throw new functions.https.HttpsError("permission-denied", "Only admin can send rejection notifications");
      }

      // Get tenant info
      const tenantDoc = await db.collection("tenants").doc(tenantId).get();
      const tenantData = tenantDoc.exists ? tenantDoc.data() : { name: "Paguyuban" };

      // Format phone (08 -> 628)
      let phone = memberPhone;
      if (phone.startsWith("0")) {
        phone = "62" + phone.substring(1);
      }

      // Compose period list
      const periodList = periods && periods.length > 0
        ? periods.map((p, i) => `${i + 1}. ${p}`).join("\n")
        : "Lihat detail di aplikasi";

      // Compose message with rejection info
      const message = `*PEMBAYARAN DITOLAK* ❌\n\n` +
        `Halo *${memberName}*,\n` +
        `Mohon maaf, pembayaran iuran Anda *TIDAK DAPAT DIVERIFIKASI* oleh ${rejectedBy || 'Admin'} dari *${tenantData.name}*.\n\n` +
        `📋 *Periode:*\n${periodList}\n\n` +
        `💰 *Total: Rp ${formatNumber(totalAmount || 0)}*\n\n` +
        `❗ *Alasan Penolakan:*\n${rejectionReason || '-'}\n\n` +
        `────────────────\n` +
        `Silakan perbaiki bukti pembayaran dan kirim ulang di aplikasi.`;

      // Send via Fonnte using native fetch
      console.log(`Sending payment rejection to ${memberName} (${phone})...`);

      const formData = new URLSearchParams();
      formData.append('target', phone);
      formData.append('message', message);

      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 25000);

      const response = await fetch("https://api.fonnte.com/send", {
        method: "POST",
        headers: {
          "Authorization": FONTEE_TOKEN,
        },
        body: formData,
        signal: controller.signal,
      });

      clearTimeout(timeoutId);

      const responseData = await response.json();
      console.log(`Fonnte response for payment rejection:`, JSON.stringify(responseData));

      if (responseData && responseData.status === true) {
        return {
          success: true,
          message: `Notifikasi penolakan terkirim ke ${memberName}`,
        };
      } else {
        console.error(`Fonnte returned error:`, JSON.stringify(responseData));
        return {
          success: false,
          message: `Gagal mengirim notifikasi: ${responseData.reason || 'Unknown error'}`,
        };
      }

    } catch (e) {
      if (e.name === 'AbortError') {
        console.error(`Request timeout after 25 seconds`);
        return { success: false, message: "Request timeout" };
      }
      console.error("Error in sendPaymentRejection:", e);
      throw new functions.https.HttpsError("internal", e.message);
    }
  });


/**
 * Trigger: New Poll Created
 * Sends WhatsApp notification to all active members
 */
exports.onPollCreate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/polls/{pollId}")
  .onCreate(async (snap, context) => {
    const poll = snap.data();
    const { tenantId } = context.params;

    console.log(`New poll created in tenant ${tenantId}: ${poll.title}`);

    try {
      // 1. Ambil semua user di tenant
      const usersSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .get();

      // 2. Kumpulkan token FCM
      const tokens = [];
      usersSnapshot.forEach((doc) => {
        const user = doc.data();
        if (user.fcmToken) {
          tokens.push(user.fcmToken);
        }
      });

      if (tokens.length === 0) {
        console.log("No device tokens found for poll notification");
        return null;
      }

      // 3. Kirim Push Notification
      const message = {
        tokens: tokens,
        notification: {
          title: `📊 Polling Baru: ${poll.title}`,
          body: poll.description || "Ada polling baru untuk Anda. Silakan berikan suara Anda!",
        },
        data: {
          type: "poll",
          pollId: snap.id,
          tenantId: tenantId,
        },
        android: {
          priority: "high",
        }
      };

      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(`Poll notification sent: ${response.successCount} success, ${response.failureCount} failed.`);

      return null;
    } catch (e) {
      console.error("Error in onPollCreate:", e);
      return null;
    }
  });

/**
 * Trigger: New Event Created
 * Sends WhatsApp notification to all active members
 */
exports.onEventCreate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/events/{eventId}")
  .onCreate(async (snap, context) => {
    const event = snap.data();
    const { tenantId } = context.params;

    console.log(`New event created in tenant ${tenantId}: ${event.title}`);

    try {
      // 1. Ambil semua user di tenant
      const usersSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .get();

      // 2. Kumpulkan token FCM
      const tokens = [];
      usersSnapshot.forEach((doc) => {
        const user = doc.data();
        if (user.fcmToken) {
          tokens.push(user.fcmToken);
        }
      });

      if (tokens.length === 0) {
        console.log("No device tokens found for event notification");
        return null;
      }

      // Event type label
      const typeLabels = {
        kumpul: "Kumpul",
        rapat: "Rapat",
        kerjaBakti: "Kerja Bakti",
        lainnya: "Acara",
      };
      const typeLabel = typeLabels[event.eventType] || "Acara";

      // 3. Kirim Push Notification
      const message = {
        tokens: tokens,
        notification: {
          title: `📅 ${typeLabel} Baru: ${event.title}`,
          body: event.description || `Ada ${typeLabel} baru untuk Anda. Silakan cek detailnya!`,
        },
        data: {
          type: "event",
          eventId: snap.id,
          tenantId: tenantId,
        },
        android: {
          priority: "high",
        }
      };

      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(`Event notification sent: ${response.successCount} success, ${response.failureCount} failed.`);

      return null;
    } catch (e) {
      console.error("Error in onEventCreate:", e);
      return null;
    }
  });



/**
 * Trigger: New Feed Post Created
 * Sends Push Notification to Chairman if the post requires moderation (pending)
 */
exports.onFeedCreate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/feeds/{feedId}")
  .onCreate(async (snap, context) => {
    const feed = snap.data();
    const { tenantId, feedId } = context.params;

    if (feed.status !== "pending") return null;

    console.log(`New pending post detected in ${tenantId}: ${feedId} by ${feed.authorName}`);

    try {
      // 1. Get count of all pending posts in this tenant
      const pendingSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("feeds")
        .where("status", "==", "pending")
        .get();
      
      const pendingCount = pendingSnapshot.size;

      // 2. Get all users with role 'ketua'
      const chairmenSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .where("role", "==", "ketua")
        .get();

      const tokens = [];
      chairmenSnapshot.forEach((doc) => {
        const user = doc.data();
        if (user.fcmToken) {
          tokens.push(user.fcmToken);
        }
      });

      if (tokens.length === 0) {
        console.log("No chairman found with fcmToken in tenant " + tenantId);
        return null;
      }

      // 3. Send Push Notification
      const message = {
        tokens: tokens,
        notification: {
          title: `📝 Moderasi Postingan`,
          body: `Ada ${pendingCount} postingan menunggu moderasi. Postingan terbaru dari: ${feed.authorName}`,
        },
        data: {
          type: "feed_moderation",
          feedId: feedId,
          tenantId: tenantId,
        },
        android: {
          priority: "high",
        }
      };

      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(`Moderation notification sent: ${response.successCount} success to chairmen.`);

      return null;
    } catch (e) {
      console.error("Error in onFeedCreate:", e);
      return null;
    }
  });


/**
 * Trigger: Feed Post Updated
 * Sends Push Notification to the Author when their post is approved or rejected
 */
exports.onFeedUpdate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/feeds/{feedId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    const { tenantId, feedId } = context.params;

    // Only proceed if status has changed
    if (before.status === after.status) return null;

    // We only care about transitions from 'pending'
    if (before.status !== "pending") return null;

    let title = "";
    let body = "";

    if (after.status === "approved") {
      title = "✅ Postingan Disetujui";
      body = "Postingan Anda telah disetujui dan kini dapat dilihat oleh anggota lain.";
    } else if (after.status === "rejected") {
      title = "❌ Postingan Belum Disetujui";
      body = "Mohon maaf, postingan Anda belum dapat disetujui oleh moderasi.";
    } else {
      return null;
    }

    console.log(`Feed status changed in ${tenantId}: ${feedId} to ${after.status}. Notifying author ${after.authorId}`);

    try {
      // 1. Get Author Member record to find linkedUserId
      const memberDoc = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("members")
        .doc(after.authorId)
        .get();

      if (!memberDoc.exists) {
        console.log(`Author member ${after.authorId} not found`);
        return null;
      }

      const member = memberDoc.data();
      if (!member.linkedUserId) {
        console.log(`Author member ${after.authorId} has no linkedUserId`);
        return null;
      }

      // 2. Get User record to find fcmToken
      const userDoc = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .doc(member.linkedUserId)
        .get();

      if (!userDoc.exists) {
        console.log(`Author user ${member.linkedUserId} not found`);
        return null;
      }

      const user = userDoc.data();
      if (!user.fcmToken) {
        console.log(`Author user ${member.linkedUserId} has no fcmToken`);
        return null;
      }

      // 3. Send Push Notification
      const message = {
        token: user.fcmToken,
        notification: {
          title: title,
          body: body,
        },
        data: {
          type: "feed_status",
          feedId: feedId,
          tenantId: tenantId,
          status: after.status,
        },
        android: {
          priority: "high",
        }
      };

      await admin.messaging().send(message);
      console.log(`Status notification sent to author ${after.authorName}`);

      return null;
    } catch (e) {
      console.error("Error in onFeedUpdate:", e);
      return null;
    }
  });

/**
 * Trigger: Arisan Winner Drawn
 * Sends Push Notification to all participants when a winner is determined
 */
exports.onArisanWinnerUpdate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/arisan/{arisanId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    const { tenantId, arisanId } = context.params;

    const beforeRounds = before.rounds || [];
    const afterRounds = after.rounds || [];

    // Find if a new winner was drawn
    let newWinnerRound = null;

    if (afterRounds.length > beforeRounds.length) {
      const latestRound = afterRounds[afterRounds.length - 1];
      if (latestRound.winnerId && latestRound.winnerName) {
        newWinnerRound = latestRound;
      }
    } else if (afterRounds.length === beforeRounds.length && afterRounds.length > 0) {
      const lastIdx = afterRounds.length - 1;
      if (!beforeRounds[lastIdx].winnerId && afterRounds[lastIdx].winnerId) {
        newWinnerRound = afterRounds[lastIdx];
      }
    }

    if (!newWinnerRound) return null;

    console.log(`New Arisan winner detected in ${arisanId}: ${newWinnerRound.winnerName} for round ${newWinnerRound.roundNumber}`);

    try {
      // 1. Get all participating member IDs
      const memberIds = after.memberIds || [];
      if (memberIds.length === 0) return null;

      // 2. Fetch all members to get linkedUserIds
      const memberDocs = await Promise.all(
        memberIds.map(id => 
          db.collection("tenants").doc(tenantId).collection("members").doc(id).get()
        )
      );

      const userIds = [];
      memberDocs.forEach(doc => {
        if (doc.exists) {
          const m = doc.data();
          if (m.linkedUserId) {
            userIds.add ? userIds.push(m.linkedUserId) : userIds.push(m.linkedUserId);
          }
        }
      });

      if (userIds.length === 0) return null;

      // 3. Fetch user documents to get fcmTokens
      const userDocs = await Promise.all(
        userIds.map(uid => 
          db.collection("tenants").doc(tenantId).collection("users").doc(uid).get()
        )
      );

      const tokens = [];
      userDocs.forEach(doc => {
        if (doc.exists) {
          const u = doc.data();
          if (u.fcmToken) {
            tokens.push(u.fcmToken);
          }
        }
      });

      if (tokens.length === 0) {
        console.log("No device tokens found for Arisan notification");
        return null;
      }

      // 4. Send Push Notification
      const arisanName = after.name || "Arisan";
      const message = {
        tokens: tokens,
        notification: {
          title: `🎉 Pemenang Arisan: ${newWinnerRound.winnerName}`,
          body: `Selamat kepada ${newWinnerRound.winnerName} yang telah memenangkan ${arisanName} Putaran ${newWinnerRound.roundNumber}!`,
        },
        data: {
          type: "arisan",
          arisanId: arisanId,
          tenantId: tenantId,
        },
        android: {
          priority: "high",
        }
      };

      const response = await admin.messaging().sendEachForMulticast(message);
      console.log(`Arisan notification sent: ${response.successCount} success, ${response.failureCount} failed.`);

      return null;
    } catch (e) {
      console.error("Error in onArisanWinnerUpdate:", e);
      return null;
    }
  });

/**
 * Trigger notification when a new waste collection request is created
 * Notifies Admins
 */
exports.onWasteCollectionCreate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/waste_collections/{collectionId}")
  .onCreate(async (snap, context) => {
    const request = snap.data();
    const { tenantId } = context.params;

    console.log(`New waste collection request in tenant ${tenantId} from ${request.userName}`);

    try {
      const adminsSnapshot = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .where("role", "in", ["admin", "ketua", "pengelola"])
        .get();

      const tokens = [];
      adminsSnapshot.forEach((doc) => {
        const user = doc.data();
        if (user.fcmToken) tokens.push(user.fcmToken);
      });

      if (tokens.length === 0) {
        console.log("No admin tokens found for waste collection notification");
        return null;
      }

      const message = {
        tokens: tokens,
        notification: {
          title: "🚛 Jemput Sampah!",
          body: `Ada permintaan penjemputan baru dari ${request.userName}.`,
        },
        data: {
          type: "admin_collections",
          tenantId: tenantId,
          requestId: snap.id,
        }
      };

      await admin.messaging().sendEachForMulticast(message);
      return null;
    } catch (error) {
      console.error("Error in onWasteCollectionCreate:", error);
      return null;
    }
  });

/**
 * Trigger notification when waste collection status is updated
 * Notifies Member
 */
exports.onWasteCollectionUpdate = functions
  .region("asia-southeast1")
  .firestore.document("tenants/{tenantId}/waste_collections/{collectionId}")
  .onUpdate(async (change, context) => {
    const newData = change.after.data();
    const oldData = change.before.data();
    const { tenantId } = context.params;

    if (newData.status === oldData.status) return null;

    try {
      const userDoc = await db
        .collection("tenants")
        .doc(tenantId)
        .collection("users")
        .doc(newData.userId)
        .get();

      if (userDoc.exists) {
        const user = userDoc.data();
        if (user.fcmToken) {
          let title = "🚛 Update Penjemputan";
          let body = "";

          if (newData.status === "scheduled") {
            body = `Penjemputan sampah Anda telah dijadwalkan pada ${newData.scheduledDate}.`;
          } else if (newData.status === "completed") {
            body = "Penjemputan sampah Anda telah selesai. Terima kasih!";
          } else if (newData.status === "cancelled") {
            body = "Permintaan penjemputan sampah Anda telah dibatalkan.";
          }

          if (body) {
            await admin.messaging().send({
              token: user.fcmToken,
              notification: { title, body },
              data: {
                type: "waste_collection_history",
                tenantId: tenantId,
              }
            });
          }
        }
      }
      return null;
    } catch (error) {
      console.error("Error in onWasteCollectionUpdate:", error);
      return null;
    }
  });

// Helper function for datetime formatting
function formatDateTime(date) {
  if (!date) return "TBD";
  const options = { weekday: 'long', year: 'numeric', month: 'long', day: 'numeric', hour: '2-digit', minute: '2-digit' };
  return new Intl.DateTimeFormat('id-ID', options).format(date);
}
/**
 * Midtrans Webhook Handler
 * Verifies and processes automated payments
 */
exports.midtransWebhook = functions
  .region("asia-southeast1")
  .https.onRequest(async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    const notification = req.body;
    const { order_id, status_code, gross_amount, signature_key, transaction_status } = notification;

    // 1. Verify Signature
    // Server Key should be set in Firebase Config: firebase functions:config:set midtrans.server_key="YOUR_KEY"
    const serverKey = functions.config().midtrans?.server_key || "PLACEHOLDER_SERVER_KEY";
    
    const hash = crypto.createHash("sha512")
      .update(`${order_id}${status_code}${gross_amount}${serverKey}`)
      .digest("hex");

    if (hash !== signature_key) {
      console.error("Invalid Midtrans Signature");
      // Even if invalid, we return 200 to Midtrans to stop retries, but log as error
      res.status(200).send("Invalid Signature");
      return;
    }

    console.log(`Processing Midtrans Webhook for Order: ${order_id}, Status: ${transaction_status}`);

    try {
      // Find the payment order in collectionGroup to identify tenant
      const orderQuery = await db.collectionGroup("payment_orders")
        .where("orderId", "==", order_id)
        .limit(1)
        .get();

      if (orderQuery.empty) {
        console.error(`Order ${order_id} not found`);
        res.status(200).send("Order Not Found");
        return;
      }

      const orderDoc = orderQuery.docs[0];
      const orderData = orderDoc.data();
      // Path: tenants/{tenantId}/payment_orders/{orderId}
      const tenantId = orderDoc.ref.parent.parent.id;
      const contributionIds = orderData.contributionIds;

      if (transaction_status === "settlement" || transaction_status === "capture") {
        // Payment Success
        const batch = db.batch();
        const paidAt = admin.firestore.Timestamp.now();

        for (const id of contributionIds) {
          const contribRef = db.collection("tenants").doc(tenantId).collection("contributions").doc(id);
          batch.update(contribRef, {
            status: "paid",
            paymentMethod: "midtrans",
            paidAt: paidAt,
            verifiedBy: "system_midtrans",
          });
        }

        // Create Transaction Record
        const transactionRef = db.collection("tenants").doc(tenantId).collection("transactions").doc();
        batch.set(transactionRef, {
          tenantId: tenantId,
          memberId: orderData.memberId || null,
          memberName: orderData.memberName || "System",
          type: "contributionPayment",
          paymentMethod: "midtrans",
          amount: orderData.totalAmount,
          description: `Pembayaran Iuran Kas (Order: ${order_id})`,
          referenceId: order_id,
          createdAt: paidAt,
          createdBy: "system_midtrans",
        });

        // Mark order as paid
        batch.update(orderDoc.ref, { 
          status: "paid", 
          updatedAt: paidAt,
          midtrans_status: transaction_status 
        });

        await batch.commit();
        console.log(`Order ${order_id}: Updated ${contributionIds.length} contributions to paid.`);
      } else if (["deny", "cancel", "expire"].includes(transaction_status)) {
        // Payment Failed/Expired
        await orderDoc.ref.update({ 
          status: "failed", 
          midtrans_status: transaction_status,
          updatedAt: admin.firestore.Timestamp.now()
        });
        console.log(`Order ${order_id}: Payment failed with status ${transaction_status}`);
      }

      res.status(200).send("OK");
    } catch (error) {
      console.error("Webhook processing error:", error);
      res.status(500).send("Internal Error");
    }
  });
