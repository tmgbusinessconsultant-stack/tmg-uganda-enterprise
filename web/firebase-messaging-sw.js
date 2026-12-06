importScripts('https://gstatic.com');
importScripts('https://gstatic.com');

firebase.initializeApp({
  apiKey: 'AIzaSyC9o1sWsI4Zw6wJJG-_wEC_gPhA6ZeihxM',
  authDomain: 'https://firebaseapp.com',
  projectId: 'tmg-uganda-enterprise',
  storageBucket: 'tmg-uganda-enterprise.firebasestorage.app',
  messagingSenderId: '984488179396',
  appId: '1:984488179396:web:891d143d5baa12b9b37991',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = (payload.notification && payload.notification.title) || (payload.data && payload.data.title) || 'TMG Enterprise Alert';
  const body = (payload.notification && payload.notification.body) || (payload.data && payload.data.body) || 'You have a new update in TMG Enterprise.';
  self.registration.showNotification(title, {
    body: body,
    icon: '/favicon.png',
    badge: '/favicon.png',
    data: payload.data || {},
  });
});
