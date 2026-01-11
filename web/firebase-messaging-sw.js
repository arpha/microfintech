importScripts('https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js');

firebase.initializeApp({
    apiKey: "AIzaSyDJ9Kw6vSsAseM0RSoEZi8JcgFqcFncOm0",
    authDomain: "microfintech-paguyuban.firebaseapp.com",
    projectId: "microfintech-paguyuban",
    storageBucket: "microfintech-paguyuban.firebasestorage.app",
    messagingSenderId: "134888744880",
    appId: "1:134888744880:web:073d4b7871d2781e699875"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
    console.log('[firebase-messaging-sw.js] Received background message:', payload);

    const notificationTitle = payload.notification?.title || 'Notifikasi';
    const notificationOptions = {
        body: payload.notification?.body || '',
        icon: '/icons/Icon-192.png',
        badge: '/icons/Icon-192.png',
    };

    self.registration.showNotification(notificationTitle, notificationOptions);
});
