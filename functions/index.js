const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

/**
 * Scheduled function to auto-generate monthly contributions
 * Runs on the 1st of every month at 00:05 (midnight + 5 mins for safety)
 * 
 * Cron: "5 0 1 * *" = At 00:05 on day 1 of every month
 */
exports.generateMonthlyContributions = functions
  .region("asia-southeast1") // Jakarta region
  .pubsub.schedule("5 0 1 * *")
  .timeZone("Asia/Jakarta")
  .onRun(async (context) => {
    console.log("Starting monthly contribution generation...");

    const now = new Date();
    const year = now.getFullYear();
    const month = now.getMonth() + 1; // JavaScript months are 0-indexed

    try {
      // Get all tenants
      const tenantsSnapshot = await db.collection("tenants").get();

      let totalGenerated = 0;

      for (const tenantDoc of tenantsSnapshot.docs) {
        const tenant = tenantDoc.data();
        const tenantId = tenantDoc.id;
        const config = tenant.config || {};

        console.log(`Processing tenant: ${tenant.name || tenantId}`);

        // Get all active members
        const membersSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("members")
          .where("isActive", "==", true)
          .get();

        // Get existing contributions for this period
        const periodDate = new Date(year, month - 1, 1);
        const existingSnapshot = await db
          .collection("tenants")
          .doc(tenantId)
          .collection("contributions")
          .where("periodDate", "==", admin.firestore.Timestamp.fromDate(periodDate))
          .get();

        const existingMemberIds = new Set(
          existingSnapshot.docs.map((doc) => doc.data().memberId)
        );

        // Calculate due date
        const dueDay = config.contributionDueDay || 10;
        const dueDate = new Date(year, month - 1, dueDay);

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
            continue; // Member joined this month or later, skip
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
            uniqueCode: uniqueCodeCounter,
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

        console.log(`Tenant ${tenantId}: processed ${membersSnapshot.size} members`);
      }

      console.log(`Monthly contribution generation complete. Total generated: ${totalGenerated}`);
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
      await exports.generateMonthlyContributions.run();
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
