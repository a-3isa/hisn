import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';

admin.initializeApp();

const HEALTH_CHECK_TOPIC = 'health_check';

function buildHealthCheckMessage(timestamp: number): admin.messaging.Message {
  return {
    data: {
      type: 'health_check',
      timestamp: timestamp.toString(),
    },
    topic: HEALTH_CHECK_TOPIC,
    android: {
      priority: 'high',
      ttl: 60 * 60 * 1000, // 1 hour
      restrictedPackageName: 'com.ahmed.hisn',
    },
    // iOS stays silent/data-only (no user-facing push)
    apns: {
      headers: {
        'apns-priority': '5',
      },
      payload: {
        aps: {
          'content-available': 1,
        },
      },
    },
  };
}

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

    const message = buildHealthCheckMessage(timestamp);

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

  const message = buildHealthCheckMessage(timestamp);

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
