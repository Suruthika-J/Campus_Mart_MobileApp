// ═══════════════════════════════════════════════════════════════════
//  CampusMart – Firebase Cloud Functions (Razorpay Backend)
//  File   : functions/index.js
//  Deploy : firebase deploy --only functions
//
//  3 Functions:
//   1. createRazorpayOrder  → Called by Flutter BEFORE checkout opens
//   2. verifyRazorpayPayment → Called by Flutter AFTER user pays
//   3. razorpayWebhook      → Called by Razorpay automatically on events
// ═══════════════════════════════════════════════════════════════════

const functions = require('firebase-functions');
const admin     = require('firebase-admin');
const Razorpay  = require('razorpay');
const crypto    = require('crypto');
const cors      = require('cors')({ origin: true });

admin.initializeApp();
const db = admin.firestore();

// ── Read Razorpay keys from Firebase environment config ────────────
// Set them once using:
//   firebase functions:config:set razorpay.key_id="rzp_test_xxx" razorpay.key_secret="xxx"
const KEY_ID     = functions.config().razorpay?.key_id     || 'rzp_test_REPLACE_ME';
const KEY_SECRET = functions.config().razorpay?.key_secret || 'REPLACE_ME';
const WEBHOOK_SECRET = functions.config().razorpay?.webhook_secret || '';

// Create Razorpay SDK instance
const razorpay = new Razorpay({ key_id: KEY_ID, key_secret: KEY_SECRET });

// ═══════════════════════════════════════════════════════════════════
//  FUNCTION 1: createRazorpayOrder
//
//  Flutter calls this FIRST before opening the payment sheet.
//  Razorpay needs a server-generated order_id for secure payments.
//
//  Called from Flutter via:
//    FirebaseFunctions.instance.httpsCallable('createRazorpayOrder')
//
//  Input  : { amountInPaise: 75000, itemId: "xxx", itemTitle: "Mouse" }
//  Output : { orderId: "order_xxx", amount: 75000, currency: "INR", keyId: "rzp_test_xxx" }
// ═══════════════════════════════════════════════════════════════════
exports.createRazorpayOrder = functions.https.onCall(async (data, context) => {
  // ── Auth check: only logged-in users can create orders ────────────
  if (!context.auth) {
    throw new functions.https.HttpsError(
      'unauthenticated',
      'You must be logged in to make a payment.'
    );
  }

  const { amountInPaise, itemId, itemTitle } = data;

  // ── Validate inputs ───────────────────────────────────────────────
  if (!amountInPaise || isNaN(amountInPaise) || amountInPaise < 100) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Invalid amount. Must be at least ₹1 (100 paise).'
    );
  }
  if (!itemId) {
    throw new functions.https.HttpsError('invalid-argument', 'itemId is required.');
  }

  try {
    // ── Create Razorpay order on their server ─────────────────────
    const order = await razorpay.orders.create({
      amount:          Math.round(amountInPaise),
      currency:        'INR',
      receipt:         `receipt_${itemId}_${Date.now()}`,
      payment_capture: 1,          // auto-capture immediately
      notes: {
        itemId,
        itemTitle:  itemTitle || '',
        buyerUid:   context.auth.uid,
        buyerEmail: context.auth.token.email || '',
      },
    });

    console.log(`[ORDER CREATED] Razorpay orderId=${order.id}  amount=₹${amountInPaise / 100}  buyer=${context.auth.uid}`);

    // ── Save pending payment record in Firestore ──────────────────
    await db.collection('payments').doc(order.id).set({
      razorpayOrderId: order.id,
      itemId,
      itemTitle:    itemTitle || '',
      amountPaise:  amountInPaise,
      amountRupees: amountInPaise / 100,
      buyerUid:     context.auth.uid,
      buyerEmail:   context.auth.token.email || '',
      status:       'created',       // created → paid → verified / failed
      createdAt:    admin.firestore.FieldValue.serverTimestamp(),
    });

    // Return what Flutter needs to open the checkout sheet
    return {
      orderId:  order.id,
      amount:   order.amount,
      currency: order.currency,
      keyId:    KEY_ID,             // Flutter needs this to init Razorpay
    };

  } catch (error) {
    console.error('[CREATE ORDER ERROR]', error);
    throw new functions.https.HttpsError(
      'internal',
      `Failed to create payment order: ${error.message}`
    );
  }
});

// ═══════════════════════════════════════════════════════════════════
//  FUNCTION 2: verifyRazorpayPayment
//
//  After the user pays, Razorpay SDK returns 3 tokens.
//  We MUST verify the HMAC-SHA256 signature server-side.
//  This is the most critical security step — prevents fake payments.
//
//  Called from Flutter via:
//    FirebaseFunctions.instance.httpsCallable('verifyRazorpayPayment')
//
//  Input:
//    {
//      razorpayOrderId:   "order_xxx",
//      razorpayPaymentId: "pay_xxx",
//      razorpaySignature: "abc123...",
//      // order details to save
//      itemId, itemTitle, itemPrice, imageUrl,
//      sellerId, sellerEmail, address, phone
//    }
//
//  Output: { success: true, paymentId: "pay_xxx" }
// ═══════════════════════════════════════════════════════════════════
exports.verifyRazorpayPayment = functions.https.onCall(async (data, context) => {
  // ── Auth check ────────────────────────────────────────────────────
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Must be logged in.');
  }

  const {
    razorpayOrderId,
    razorpayPaymentId,
    razorpaySignature,
    // order fields
    itemId,
    itemTitle,
    itemPrice,
    imageUrl,
    sellerId,
    sellerEmail,
    address,
    phone,
  } = data;

  // ── Validate required fields ──────────────────────────────────────
  if (!razorpayOrderId || !razorpayPaymentId || !razorpaySignature) {
    throw new functions.https.HttpsError(
      'invalid-argument',
      'Missing payment verification fields.'
    );
  }

  // ── HMAC-SHA256 Signature Verification ───────────────────────────
  // Razorpay signs: "orderId|paymentId" using your KEY_SECRET
  const body     = `${razorpayOrderId}|${razorpayPaymentId}`;
  const expected = crypto
    .createHmac('sha256', KEY_SECRET)
    .update(body)
    .digest('hex');

  if (expected !== razorpaySignature) {
    // Log fraud attempt
    console.error(`[FRAUD ATTEMPT] signature mismatch for order=${razorpayOrderId}`);

    // Update payment record as failed
    await db.collection('payments').doc(razorpayOrderId).update({
      status:    'fraud_detected',
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    }).catch(() => {});

    throw new functions.https.HttpsError(
      'permission-denied',
      'Payment signature verification failed. Possible fraud detected.'
    );
  }

  console.log(`[PAYMENT VERIFIED] order=${razorpayOrderId}  pay=${razorpayPaymentId}  buyer=${context.auth.uid}`);

  // ── Use a Firestore batch to do everything atomically ─────────────
  const batch = db.batch();

  // 1. Create the order document
  const orderRef = db.collection('orders').doc();
  batch.set(orderRef, {
    itemId,
    itemTitle,
    itemPrice,
    imageUrl,
    buyerId:           context.auth.uid,
    buyerEmail:        context.auth.token.email || '',
    sellerId,
    sellerEmail,
    address,
    phone,
    paymentMethod:     'Razorpay',
    razorpayOrderId,
    razorpayPaymentId,
    status:            'Pending',
    notificationSent:  false,
    createdAt:         admin.firestore.FieldValue.serverTimestamp(),
  });

  // 2. Update the payment record to verified
  const paymentRef = db.collection('payments').doc(razorpayOrderId);
  batch.update(paymentRef, {
    status:            'verified',
    razorpayPaymentId,
    firestoreOrderId:  orderRef.id,
    verifiedAt:        admin.firestore.FieldValue.serverTimestamp(),
  });

  await batch.commit();

  return {
    success:         true,
    paymentId:       razorpayPaymentId,
    orderId:         razorpayOrderId,
    firestoreOrderId: orderRef.id,
    message:         'Payment verified and order placed successfully!',
  };
});

// ═══════════════════════════════════════════════════════════════════
//  FUNCTION 3: razorpayWebhook  (HTTP trigger, not callable)
//
//  Razorpay POSTs events here automatically (payment.captured,
//  payment.failed, refund.created, etc.)
//
//  Set in Razorpay Dashboard → Settings → Webhooks:
//    URL: https://<region>-<project>.cloudfunctions.net/razorpayWebhook
//    Secret: same as RAZORPAY_WEBHOOK_SECRET you configured
//
//  This acts as a safety net — if Flutter crashes after payment,
//  the order still gets updated from the webhook.
// ═══════════════════════════════════════════════════════════════════
exports.razorpayWebhook = functions.https.onRequest((req, res) => {
  cors(req, res, async () => {
    if (req.method !== 'POST') {
      return res.status(405).send('Method not allowed');
    }

    // ── Verify webhook signature if secret is set ─────────────────
    if (WEBHOOK_SECRET) {
      const receivedSig = req.headers['x-razorpay-signature'];
      const rawBody     = JSON.stringify(req.body);
      const expectedSig = crypto
        .createHmac('sha256', WEBHOOK_SECRET)
        .update(rawBody)
        .digest('hex');

      if (receivedSig !== expectedSig) {
        console.warn('[WEBHOOK] Invalid signature – ignored');
        return res.status(400).json({ error: 'Invalid webhook signature' });
      }
    }

    const event   = req.body.event;
    const payload = req.body.payload;

    console.log(`[WEBHOOK] Event received: ${event}`);

    try {
      switch (event) {

        case 'payment.captured': {
          // Payment was captured (auto or manual)
          const payment = payload.payment.entity;
          const orderId = payment.order_id;

          await db.collection('payments').doc(orderId).set({
            status:            'captured',
            razorpayPaymentId: payment.id,
            capturedAt:        admin.firestore.FieldValue.serverTimestamp(),
            webhookConfirmed:  true,
          }, { merge: true });

          console.log(`[WEBHOOK] Payment captured: pay=${payment.id} order=${orderId}`);
          break;
        }

        case 'payment.failed': {
          const payment = payload.payment.entity;
          const orderId = payment.order_id;

          await db.collection('payments').doc(orderId).set({
            status:           'failed',
            failureReason:    payment.error_description || 'Unknown',
            failedAt:         admin.firestore.FieldValue.serverTimestamp(),
            webhookConfirmed: true,
          }, { merge: true });

          console.log(`[WEBHOOK] Payment failed: pay=${payment.id} order=${orderId}`);
          break;
        }

        case 'refund.created': {
          const refund  = payload.refund.entity;
          const orderId = refund.order_id;

          await db.collection('payments').doc(orderId).set({
            status:           'refunded',
            refundId:         refund.id,
            refundAmount:     refund.amount,
            refundedAt:       admin.firestore.FieldValue.serverTimestamp(),
          }, { merge: true });

          console.log(`[WEBHOOK] Refund created: refund=${refund.id}`);
          break;
        }

        default:
          console.log(`[WEBHOOK] Unhandled event: ${event}`);
      }

      res.status(200).json({ received: true });

    } catch (error) {
      console.error('[WEBHOOK ERROR]', error);
      res.status(500).json({ error: 'Webhook processing failed' });
    }
  });
});