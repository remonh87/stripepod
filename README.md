# StripePod: Fullstack Flutter Payments starter kit

**The "Vertical Slice" Boilerplate for robust Flutter payments.**

![StripePod Featured](stripe_pod_featured.png)

*Maintained by [Remon Helmond](https://remonhelmond.com)*

---

## ⚡ The Opportunity
When Serverpod came out it was a game changer for Flutter developers because now we could build full-stack applications with a single language (Dart). It is now possible to integrate payments in backend and frontend (on 3 different platforms: Web, Android and iOS) in a single codebase and in just a few hours.


## ✅ The Solution

This repository is a clean, vertical slice of a production payment flow, on iOS, Android and the web. It includes:

- **One-time payments**: Stripe Payment Sheet on mobile (card, Apple Pay, Google Pay) and the Payment Element on the web
- **Subscriptions**: plans read live from your Stripe prices, subscribe, upgrade to a higher plan with proration (including 3-D Secure), and cancel at the end of the period
- **Secure webhooks**: signatures are verified, and every event is checked against the Stripe API, so duplicate and out-of-order events are harmless
- **Database records**: payment and subscription status stored in Postgres, not in memory
- **Authentication**: email and password sign-in with Serverpod's auth module and its built-in sign-in UI; every payment and subscription belongs to the user who made it
- **Serverpod 4.1**: with its embedded Postgres, so local development needs no Docker

## 🏗 Architecture

We follow the **"Verify, Don't Trust"** principle. The App handles the UI, but the Server handles the logic.

After sign-in the app opens on a menu with two flows: **One-time payment** and **Subscription**. A one-time payment works like this:

1. **App**: Requests a PaymentIntent from Serverpod backend
2. **Server**: Creates an Intent and logs a pending record in the database
3. **App**: Displays the native Stripe Payment Sheet (mobile) or PaymentElement (web)
4. **Stripe**: Charges the card and fires a webhook to Serverpod
5. **Server**: Validates the webhook signature, fetches the PaymentIntent from Stripe, and updates the database record to `succeeded`

Subscriptions follow the same pattern: the server creates the subscription in Stripe, the app confirms the first invoice's payment, and webhooks keep the stored status in sync. See [Subscriptions](#8-subscriptions).

## 🛠 Prerequisites

- **Flutter SDK** (Latest Stable)
- **Serverpod** (Version 4.1+) see [serverpod docs](https://docs.serverpod.dev/next/)
- **Stripe Account & Stripe CLI** (For local webhook testing) [See stripe docs](https://stripe.com/docs/stripe-cli)

Docker is not needed for local development: Serverpod starts an embedded Postgres from `stripepod_server/.serverpod/` and downloads its binaries the first time.

## 🚀 Quick Start (Integration in < 10 Mins)

### 1. Server configuration

All commands start from the repository root. Duplicate the password template and fill in your secrets.

```bash
cp stripepod_server/config/passwords.yaml.example stripepod_server/config/passwords.yaml
```

**Edit `passwords.yaml`**: Replace every placeholder. The Stripe Secret Key (`sk_test_...`) comes from the Stripe Dashboard; the webhook secret comes in step 3.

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

### 2. App configuration

Copy the app's environment file and add your Stripe **publishable** key (`pk_test_...`).

```bash
cp stripepod_flutter/lib/src/env.example.dart stripepod_flutter/lib/src/env.dart
```

`env.dart` is ignored by git.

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

Apply the database migrations (creates the `payments` and `subscriptions` tables and the authentication tables) and start the server. This also starts the embedded Postgres.

```bash
cd stripepod_server
dart bin/main.dart --apply-migrations
```

### 5. Run the App

In a second terminal, launch the Flutter client.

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

The **Subscription** card on the menu opens the plans: every active recurring price in your Stripe account, following [Stripe's subscription guide](https://docs.stripe.com/billing/subscriptions/build-subscriptions). Prices without a fixed amount, such as tiered ones, are not listed.

Create at least one recurring price, in test mode. Create two or more with the same interval to try upgrades. For example, a $10/month plan:

```bash
stripe prices create --unit-amount=1000 --currency=usd \
  -d "recurring[interval]=month" -d "product_data[name]=StripePod monthly"
```

Once subscribed, the screen shows the current plan, the next payment date and the card it is charged to. From there a subscriber can:

- **Upgrade** to a more expensive plan with the same interval and currency. The prorated difference is charged at once, and the plan only changes after that payment succeeds. If the bank asks for 3-D Secure, the app shows the challenge.
- **Cancel** at the end of the current period. The plan stays active until then, and the user can subscribe again afterwards.

A user can have one active or past-due subscription at a time. The server keeps the status up to date from these events. `stripe listen --all-snapshot` forwards them already; for a Dashboard webhook endpoint, add:

- `invoice.paid`
- `invoice.payment_failed`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `customer.subscription.pending_update_applied` and `customer.subscription.pending_update_expired` (upgrades)
- `payment_intent.succeeded` and `payment_intent.payment_failed` (one-time payments)

> Webhook events must use API version `2025-03-31.basil` or later. Older versions put the subscription id elsewhere in the invoice, and the event is ignored. With the CLI, add `--latest` to `stripe listen` if your account's default version is older.

### 9. Tests and test data

```bash
(cd stripepod_server && dart test)     # integration tests; Stripe is mocked
(cd stripepod_flutter && flutter test) # widget tests
```

To start over in test mode, `stripepod_server/scripts/reset_test_customers.sh` deletes every Stripe test customer the app created, which also cancels their subscriptions, and empties the local `subscriptions` table. It needs the `stripe` CLI, `jq` and a running server, and asks before deleting anything.

## 🧐 Pragmatic Notes (Why we built it this way)

### 1. The Database Log vs. In-Memory

You will notice we generate a table `payments` and write to it immediately when an intent is created.

> **Tip**: Never rely on in-memory state for payments. If your server restarts during a transaction, the record is lost. Always write to disk (DB).

### 2. The Hardcoded Product

The one-time payment sells a single product that `ProductEndpoint` returns from code ($100.00). The price is set on the server, so the app cannot change the amount. Subscription plans, by contrast, are read from your Stripe prices.

> **Tip**: In a real app you would fetch products from the database or from Stripe; for this starter kit we prioritized readability over completeness.

### 3. Payments Belong to Users

The payment and subscription endpoints require a signed-in user. `pay` stores that user's id on the payment, and the subscription endpoints only act on the signed-in user's own subscription. `getPaymentById` only returns your own payments; someone else's payment gives the same "not found" error as a missing one, so the endpoint does not reveal which payment ids exist.

> **Tip**: Authorization lives on the server. Hiding a button in the app does not protect an endpoint.

### 4. No State Management Package

We used `StatefulWidget` and `ValueNotifier` instead of Bloc/Riverpod. Besides Serverpod and Stripe, the app only adds `go_router`, which handles the redirects back from Stripe on the web.

> **Tip**: Dependencies are debt. This boilerplate is designed to be copy-pasted into any architecture without conflicting with your existing state management.

---

**Disclaimer**: This code is provided "as is" for educational purposes. Always perform a security audit before deploying financial code to production. Payments now require a signed-in user, but before using this code in production you should still add rate limiting on the payment and subscription endpoints, app attestation, and real email delivery for verification codes.