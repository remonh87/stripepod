# StripePod: Fullstack Flutter Payments starter kit

**The "Vertical Slice" Boilerplate for robust Flutter payments.**

![StripePod Featured](stripe_pod_featured.png)

*Maintained by [Remon Helmond](https://remonhelmond.com)*

---

## ⚡ The Opportunity
When Serverpod came out it was a game changer for Flutter developers because now we could build full-stack applications with a single language (Dart). It is now possible to integrate payments in backend and frontend (on 3 different platforms: Web, Android and iOS) in a single codebase and in just a few hours.


## ✅ The Solution

This repository is a clean, vertical slice of a production payment flow. It uses:

- **Serverpod 4.0**: Leveraging the latest backend architecture
- **Stripe Payment Sheet**: Native UI for Card, Apple Pay, and Google Pay
- **Secure Webhooks**: Verifying signatures and handling idempotency
- **Database Logging**: Storing payment status in Postgres (not in memory)
- **Authentication**: Email + password sign-in with Serverpod's auth module and built-in sign-in UI; every payment belongs to the user who made it

## 🏗 Architecture

We follow the **"Verify, Don't Trust"** principle. The App handles the UI, but the Server handles the logic.

1. **App**: Requests a PaymentIntent from Serverpod backend
2. **Server**: Creates an Intent and logs a pending record in the database
3. **App**: Displays the native Stripe Payment Sheet (mobile) or PaymentElement (web)
4. **Stripe**: Charges the card and fires a webhook to Serverpod
5. **Server**: Validates the webhook signature and updates the database record to `succeeded`

## 🛠 Prerequisites

- **Flutter SDK** (Latest Stable)
- **Serverpod** (Version 4.0+) see [serverpod docs](https://docs.serverpod.dev/next/)
- **Docker Desktop** (Running)
- **Stripe Account & Stripe CLI** (For local webhook testing) [See stripe docs](https://stripe.com/docs/stripe-cli)

## 🚀 Quick Start (Integration in < 10 Mins)

### 1. Infrastructure Setup

Navigate to the server directory and start the infrastructure.

```bash
cd stripepod_server
docker compose up --build --detach
```

### 2. Configuration

Duplicate the password template and fill in your secrets.

```bash
cp config/passwords.yaml.example config/passwords.yaml
```

**Edit `passwords.yaml`**: Add your Database password and Stripe Secret Key (`sk_test_...`).

#### Authentication secrets

Serverpod's auth module needs three secrets in `passwords.yaml`, one set for each run mode (`development`, `test`, `staging`, `production`):

| Key | What it does |
| --- | --- |
| `jwtHmacSha512PrivateKey` | Signs the access tokens (JWTs) the server gives out after sign-in. |
| `jwtRefreshTokenHashPepper` | A secret mixed into refresh tokens before they are hashed and stored. At least 10 characters; 32 bytes or more is recommended. |
| `emailSecretHashPepper` | A secret mixed into passwords and verification codes before they are hashed and stored. |

A *pepper* is like a salt, but it lives in your config instead of the database. If the database leaks, the attacker still can't brute-force the stored hashes without it.

Generate a value for each key (run the command once per key, and once per run mode):

```bash
openssl rand -base64 64 | tr -d '\n'
```

The `tr` removes the line break that `openssl` inserts halfway through, so you can paste the output as one value between the quotes.

> **Keep them stable.** Changing `jwtHmacSha512PrivateKey` or `jwtRefreshTokenHashPepper` signs everyone out. Changing `emailSecretHashPepper` makes every stored password stop working. Use different values in each environment and never reuse your local ones in production.

In production you can pass the secrets as environment variables instead of using the file, for example `SERVERPOD_PASSWORD_jwtHmacSha512PrivateKey`. See Serverpod's [authentication setup guide](https://docs.serverpod.dev/concepts/authentication/setup), the [JWT token manager docs](https://docs.serverpod.dev/concepts/authentication/token-managers/jwt-token-manager) (including how to rotate the signing key without signing everyone out), and the [email provider setup](https://docs.serverpod.dev/concepts/authentication/providers/email/setup).

### 3. Stripe CLI (Crucial)

To receive webhooks locally, you must tunnel them to your localhost.

**Login**: 
```bash
stripe login
```

**Start listening** and forward to your Serverpod endpoint:

```bash
stripe listen --all-snapshot --forward-to http://localhost:8082/webhook
```

Copy the **Signing Secret** (`whsec_...`) output by the CLI and add it to your `passwords.yaml` or environment config.

### 4. Run the Server

Apply the database migrations (creates the `payments` table and the authentication tables) and start the server.

```bash
dart bin/main.dart --apply-migrations
```

### 5. Run the App

Launch the Flutter client.

```bash
cd stripepod_flutter
flutter run
```

### 6. Create an Account

The app opens on the sign-in screen. Register with an email and password. No email is sent yet: in development the verification code is printed in the server log, for example:

```
Registration code for you@example.com: abcd1234
```

Password reset codes are printed the same way. In staging and production the codes are **not** logged; plug in a real email sender in `stripepod_server/lib/src/auth/verification_code_sender.dart` before you deploy.

> **Upgrading an existing database?** The `userId` column on `payments` is nullable so the migration keeps your existing rows. Payments created before this change have no owner and cannot be read through `getPaymentById`.

### 7. Wallets (Apple Pay and Google Pay)

The native payment sheet offers Google Pay and Apple Pay next to cards. The server only creates the PaymentIntent, which carries the amount and currency. The wallet settings live in the app, as in Stripe's own guides: edit the constants in `stripepod_flutter/lib/src/wallet_config.dart`. Every value is optional.

| Constant | What it does |
| --- | --- |
| `merchantDisplayName` | Name shown in the sheet. Defaults to `StripePod`. |
| `merchantCountryCode` | Country of your Stripe account. Both wallets stay off while it is `null`. |
| `appleMerchantIdentifier` | Apple Pay stays off while it is `null`. |
| `livemode` | `false` by default. Set it to `true` in production. |

**Google Pay** needs no extra setup in test mode. The sheet shows it when the Android device reports Google Pay as available, which needs Google Play services and a signed-in Google account. While `livemode` is `false` the sheet uses Google Pay's test environment, so no real card is charged.

**Apple Pay** stays off until you connect your own Apple merchant ID:

1. Create a merchant ID in your [Apple Developer account](https://developer.apple.com/account/resources/identifiers/list/merchant).
2. Create an Apple Pay certificate for that merchant ID in Stripe, following [Stripe's Apple Pay guide](https://docs.stripe.com/apple-pay?platform=ios).
3. Open `stripepod_flutter/ios/Runner.xcworkspace` in Xcode, select the Runner target, and under *Signing & Capabilities* add the **Apple Pay** capability with your merchant ID.
4. Set `appleMerchantIdentifier` in `wallet_config.dart` to the same merchant ID and rebuild the app.

> **Going to production?** Set `livemode` to `true` in `wallet_config.dart` and [request production access from Google](https://developers.google.com/pay/api/android/guides/test-and-deploy/request-prod-access). If you leave it on `false`, Google Pay keeps using its test environment and cannot take real payments.

### 8. Subscriptions

The **Subscription** button on the pay screen lists every active recurring price in your Stripe account, each with a **Select** button, following [Stripe's subscription guide](https://docs.stripe.com/billing/subscriptions/build-subscriptions). Prices without a fixed amount, such as tiered ones, are not listed.

1. Create at least one recurring price, in test mode. For example, a $10/month plan:

```bash
stripe prices create --unit-amount=1000 --currency=usd \
  -d "recurring[interval]=month" -d "product_data[name]=StripePod monthly"
```

2. Apply the migration (`dart bin/main.dart --apply-migrations`), which creates the `subscriptions` table.

The server keeps the status up to date from these events. `stripe listen --all-snapshot` forwards them already; for a Dashboard webhook endpoint, add:

- `invoice.paid`
- `invoice.payment_failed`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `payment_intent.succeeded` and `payment_intent.payment_failed` (one-time payments)

To cancel, use the Stripe Dashboard; the app shows the new status.

> Webhook events must use API version `2025-03-31.basil` or later. Older versions put the subscription id elsewhere in the invoice, and the event is ignored. With the CLI, add `--latest` to `stripe listen` if your account's default version is older.

## 🧐 Pragmatic Notes (Why we built it this way)

### 1. The Database Log vs. In-Memory

You will notice we generate a table `payments` and write to it immediately when an intent is created.

> **Tip**: Never rely on in-memory state for payments. If your server restarts during a transaction, the record is lost. Always write to disk (DB).

### 2. The "Hardcoded" Frontend

The product catalog is hardcoded in the Flutter UI.

> **Tip**: We did this to keep the boilerplate dependency-free. In a real app, you would fetch this from the DB, but for this starter kit, we prioritized readability over complexity.

### 3. Payments Belong to Users

The `pay` endpoint requires a signed-in user and stores that user's id on the payment. `getPaymentById` only returns your own payments; someone else's payment gives the same "not found" error as a missing one, so the endpoint does not reveal which payment ids exist.

> **Tip**: Authorization lives on the server. Hiding a button in the app does not protect an endpoint.

### 4. Zero Frontend Dependencies

We used `StatefulWidget` and `ValueNotifier` instead of Bloc/Riverpod. The only extra packages are Serverpod's own auth packages.

> **Tip**: Dependencies are debt. This boilerplate is designed to be copy-pasted into any architecture without conflicting with your existing state management.

---

**Disclaimer**: This code is provided "as is" for educational purposes. Always perform a security audit before deploying financial code to production. Payments now require a signed-in user, but before using this code in production you should still add rate limiting on the pay endpoint, app attestation, and real email delivery for verification codes.