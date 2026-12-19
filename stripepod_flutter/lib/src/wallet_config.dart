const merchantDisplayName = 'StripePod';

/// Two-letter ISO 3166 code of the country your Stripe account is registered
/// in. Both wallets stay off while this is null.
// ignore: unnecessary_nullable_for_final_variable_declarations
const String? merchantCountryCode = 'US';

/// Your Apple merchant ID, for example `merchant.com.example.stripepod`.
/// Apple Pay stays off while this is null; see "Wallets" in the README.
const String? appleMerchantIdentifier = null;

/// Set to true in production. While false the app uses Google Pay's test
/// environment, which cannot take real payments.
const livemode = false;
