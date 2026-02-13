import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';

admin.initializeApp();

/**
 * Cloud Function to send periodic health check FCM messages
 * to all devices subscribed to the "health_check" topic.
 * 
 * Schedule: Runs every 1 hour
 * 
 * This complements the app's 15-minute heartbeat alarm,
 * providing an additional layer of service revival if
 * the heartbeat fails or the app is killed.
 */
export const sendHealthCheck = functions.pubsub
  .schedule('every 1 hours') // Runs every hour
  .timeZone('UTC')
  .onRun(async (context) => {
    const timestamp = Date.now();
    console.log(`[${new Date().toISOString()}] Sending periodic health check FCM messages...`);

    const message = {
      data: {
        type: 'health_check',
        timestamp: timestamp.toString(),
      },
      topic: 'health_check', // Send to all devices subscribed to this topic
      android: {
        priority: 'high' as const, // High priority for Android
      },
      apns: {
        headers: {
          'apns-priority': '10', // High priority for iOS
        },
      },
    };

    try {
      const response = await admin.messaging().send(message);
      console.log(`✅ Successfully sent health check message. MessageId: ${response}`);
      console.log(`   Timestamp: ${timestamp} (${new Date(timestamp).toISOString()})`);
      return { 
        success: true, 
        messageId: response,
        timestamp: timestamp 
      };
    } catch (error: any) {
      console.error('❌ Error sending health check message:', error);
      console.error(`   Error code: ${error.code}`);
      console.error(`   Error message: ${error.message}`);
      
      // Don't throw - allow function to complete so schedule continues
      return { 
        success: false, 
        error: error.message,
        timestamp: timestamp 
      };
    }
  });

/**
 * HTTP-triggered function for manual testing or external cron services
 * 
 * Usage:
 *   curl https://YOUR_REGION-YOUR_PROJECT.cloudfunctions.net/healthCheckHttp
 * 
 * Optional: Add authentication header:
 *   curl -H "Authorization: Bearer YOUR_SECRET" https://...
 */
export const healthCheckHttp = functions.https.onRequest(async (req, res) => {
  // Optional: Add authentication (uncomment to enable)
  // const authHeader = req.headers.authorization;
  // const expectedSecret = functions.config().scheduler?.secret;
  // if (expectedSecret && authHeader !== `Bearer ${expectedSecret}`) {
  //   res.status(403).json({ error: 'Unauthorized' });
  //   return;
  // }

  const timestamp = Date.now();
  console.log(`[${new Date().toISOString()}] HTTP health check requested`);

  const message = {
    data: {
      type: 'health_check',
      timestamp: timestamp.toString(),
    },
    topic: 'health_check',
    android: {
      priority: 'high' as const,
    },
    apns: {
      headers: {
        'apns-priority': '10',
      },
    },
  };

  try {
    const response = await admin.messaging().send(message);
    console.log(`✅ Health check sent via HTTP. MessageId: ${response}`);
    res.status(200).json({ 
      success: true, 
      messageId: response,
      timestamp: timestamp,
      message: 'Health check sent successfully'
    });
  } catch (error: any) {
    console.error('❌ Error sending health check:', error);
    res.status(500).json({ 
      success: false, 
      error: error.message,
      timestamp: timestamp 
    });
  }
});
