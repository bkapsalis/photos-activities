# Store listing texts

Copy-ready texts for Google Play Console and App Store Connect. Character
limits are in brackets; every text here fits.

Links used throughout:

- Website: https://photos-activities-prod.web.app
- Privacy policy: https://photos-activities-prod.web.app/privacy
- Delete account: https://photos-activities-prod.web.app/delete-account
- Contact email: bkapsalis@gmail.com. Both stores show the listing's contact
  email publicly. Use a separate address here if you'd rather not show this
  one.

---

## Shared description

Both stores use this as the full description [4000].

```
Find your next outing in the San Francisco Bay Area.

Bill's Bay Area Fun Activities is a photo guide to places worth visiting around the Bay: hiking trails, lakes and parks, museums and historic sites.

ABOUT THE PHOTOS
I'm Bill, an amateur wildlife and nature photographer, and so far every photo in the app is one of mine, taken on location. They're a sampling of my wildlife and nature photos from the places I've visited, so you can see what a place really looks like before you go. This is my first app, and I'd love to hear what you think.

WHAT YOU CAN DO
• Browse photos by category (Hiking Areas, or Museums and Historic Sites) and by place.
• Switch between a photo grid and a large carousel.
• See where a photo was taken with one tap, pinned on a map, and get directions to the spot. This works for photos with a recorded GPS location.
• See a place's photos together on a map.
• Get an AI description of the animals in a photo with one tap: each one's name, scientific name and a few facts about it.
• Explore the most-liked photos from each place.
• Like photos, leave comments, and join each place's chat to swap tips with other visitors.

EASY TO START
Browse as a guest right away, with no account needed. Or sign in with Google, Apple or email to keep your name on your comments.

FRIENDLY BY DESIGN
Community rules, reporting and blocking, and automatic checks of new photos keep the app a pleasant place. Ads are non-personalized, and your information is never sold.

Works on phones and tablets, upright or sideways, and on the web at photos-activities-prod.web.app.
```

---

## Google Play Console

Under **Grow users → Store presence → Main store listing**:

| Field | Text |
|---|---|
| App name [30] | `Bill's Bay Area Fun Activities` |
| Short description [80] | `Real photos of Bay Area hikes, wildlife, museums and historic sites, with maps.` |
| Full description [4000] | the shared description above |
| App icon | `design/icon/play-store-icon-512.png` |
| Feature graphic | `design/store/feature-graphic-1024x500.png` |
| Phone screenshots | `build/store_shots/play-phone/` (8, 1080×2160, no transparency) |
| 7" and 10" tablet screenshots | optional; none yet |

Under **Store settings**:

- App category: **Travel & Local**
- Tags: Travel guides, Hiking, Museums (pick the closest ones Play offers)
- Contact email: see the top of this file. Website: the website link.

---

## App Store Connect

| Field | Text |
|---|---|
| Name [30] | `Bill's Bay Area Fun Activities` |
| Subtitle [30] | `Hikes, museums & history` |
| Promotional text [170] | `Real photos of Bay Area hikes, wildlife, museums and historic sites, with maps and directions. Browse as a guest, no account needed.` |
| Description [4000] | the shared description above |
| Keywords [100] | `hiking,trails,museum,history,san francisco,photos,parks,outdoors,day trip,things to do,map,guide` |
| Support URL | `https://photos-activities-prod.web.app/privacy` (its Contact section has the email address) |
| Marketing URL | `https://photos-activities-prod.web.app` |
| Privacy Policy URL | the privacy policy link |
| Copyright | `2026 Bill Kapsalis` |
| Primary category | **Travel** |
| Secondary category | **Photo & Video** |
| iPhone 6.9" screenshots | `build/store_shots/app-store-iphone/` (7, 1320×2868) |
| iPad 13" screenshots | `build/store_shots/app-store-ipad/` (6, 2064×2752) |

Apple already searches the words in the name, so the keywords skip "Bay",
"Area", "Fun" and "Activities". They have no spaces after the commas.

### Notes for the App Review team

Paste into **App Review Information → Notes** [4000]:

```
Thank you for reviewing Bill's Bay Area Fun Activities.

SIGNING IN
Tap "Continue as Guest" on the first screen to use the app without an account. Google, Apple and email sign-in also work.

UPLOADS
During launch, only the moderator (the developer) can upload photos, so reviewers will not see an upload option. Everything else is open to everyone: browsing, the map and directions, the AI animal descriptions ("More info about the animals" on a photo), likes, comments and each place's chat.

USER-GENERATED CONTENT (Guideline 1.2)
- Report: tap the "⋯" menu ("Report or block") on someone else's photo, comment or chat message, then "Report".
- Block: the same "⋯" menu, then "Block [name]".
- New photos are checked automatically by AI, and the moderator reviews every report.
- Everyone agrees to the Community rules on the sign-in screen ("By continuing, you agree to the Community rules"). The rules are also under Profile.
- Contact: bkapsalis@gmail.com, also listed in the privacy policy.

ACCOUNT DELETION (Guideline 5.1.1(v))
Profile → Delete account. It deletes the account and everything it posted. Guest accounts can try it straight away.
```

If you set up a reviewer account (an email and password), enter it under
**Sign-in required**. Otherwise untick that box: guest access covers the
whole app.

---

## Privacy answers

These come from the privacy policy. Neither store counts Google's handling
of your Firebase data as "sharing", because Google processes it on your
behalf. The ads are different: Google AdMob gets some data from its ad
software in the Android and iPhone apps (see the policy's "Ads" section).

**When:** change these when the first release with ads is sent (version
1.0.4 or later), not before. The live 1.0.3 has no ads. The policy reaches
the website with that same release.

### Apple: App Privacy

Under **App Store Connect → App Privacy**:

- **Tracking:** No. The app never tracks people across other companies'
  apps or websites. Google's ad software lists its Device ID as tracking
  only for Apple's advertising identifier, which the app never gets: it
  never asks permission, and store builds don't carry the permission text.
  The ads are non-personalized (restricted data processing on every
  request).
- **Data collected** (answer **No** to "used for tracking" for every type).
  The ad rows follow the privacy manifest in Google's ads and consent SDKs:

| Data type | Linked to the person? | Used for |
|---|---|---|
| Contact Info → Name | Yes | App Functionality |
| Contact Info → Email Address | Yes | App Functionality |
| User Content → Photos or Videos | Yes | App Functionality |
| User Content → Other User Content (comments, chat) | Yes | App Functionality |
| Location → Precise Location (only on photos taken in the app) | Yes | App Functionality |
| Location → Coarse Location (Analytics and the ads work it out from the IP address) | Yes | Analytics, Third-Party Advertising, Developer's Advertising or Marketing, App Functionality |
| Identifiers → User ID | Yes | App Functionality |
| Identifiers → Device ID (Analytics' random ID; the ads' ID for this developer's apps) | Yes | Analytics, Third-Party Advertising, Developer's Advertising or Marketing |
| Usage Data → Product Interaction | Yes | Analytics, Third-Party Advertising, Developer's Advertising or Marketing, App Functionality |
| Usage Data → Advertising Data (ads seen and tapped) | Yes | Third-Party Advertising, Developer's Advertising or Marketing, Analytics |
| Diagnostics → Crash Data | Yes | App Functionality, Analytics |
| Diagnostics → Performance Data | No | Analytics, Third-Party Advertising, Developer's Advertising or Marketing, App Functionality |
| Diagnostics → Other Diagnostic Data | No | Analytics, Third-Party Advertising, Developer's Advertising or Marketing |

New since the ads: Advertising Data and Other Diagnostic Data. Changed:
Coarse Location, Device ID and Product Interaction are now linked, and
several types gained advertising purposes.

### Google Play: Data safety

Under **Policy → App content → Data safety**:

- Collects data: **Yes**. Shares data with third parties: **Yes** (Google
  AdMob, for the ads).
- Encrypted in transit: **Yes**.
- People can ask for their data to be deleted: **Yes**. Give the delete
  account link above.
- Data types (the shared ones are what Google's ad software collects; its
  purposes are advertising, analytics and fraud prevention):

| Category → type | Collected or shared | Required or optional | Collection purposes | Sharing purposes |
|---|---|---|---|---|
| Personal info → Name | Collected | Optional (guests have none) | App functionality, Account management | – |
| Personal info → Email address | Collected | Optional | App functionality, Account management | – |
| Personal info → User IDs | Collected | Required | App functionality, Account management | – |
| Photos and videos → Photos | Collected | Optional | App functionality | – |
| Location → Precise location | Collected | Optional | App functionality | – |
| Location → Approximate location | Both | Required | Analytics, Advertising or marketing, Fraud prevention, security, and compliance | Advertising or marketing, Analytics, Fraud prevention, security, and compliance |
| Messages → Other in-app messages (each place's chat) | Collected | Optional | App functionality | – |
| App activity → App interactions | Both | Required | Analytics, Advertising or marketing, Fraud prevention, security, and compliance | Advertising or marketing, Analytics, Fraud prevention, security, and compliance |
| App activity → Other user-generated content (comments on photos) | Collected | Optional | App functionality | – |
| App info and performance → Crash logs | Both | Required | App functionality, Analytics, Advertising or marketing, Fraud prevention, security, and compliance | Advertising or marketing, Analytics, Fraud prevention, security, and compliance |
| App info and performance → Diagnostics | Both | Required | Analytics, Advertising or marketing, Fraud prevention, security, and compliance | Advertising or marketing, Analytics, Fraud prevention, security, and compliance |
| App info and performance → Other app performance data (Performance Monitoring's start-up and network timings) | Collected | Required | Analytics | – |
| Device or other IDs (Analytics' random ID; the ads' app set ID) | Both | Required | Analytics, Advertising or marketing, Fraud prevention, security, and compliance | Advertising or marketing, Analytics, Fraud prevention, security, and compliance |

### Other Play Console forms

- **Ads:** **Yes, my app contains ads** (from the release with ads on). Play
  then shows "Contains ads" on the listing.
- **Advertising ID:** No. The Android manifest removes the permission
  that Google Analytics and the ads would add, and turns off Analytics'
  collection. The ads work without it.
- **App access:** "All functionality in my app is available without any
  access restrictions". "Continue as Guest" needs no login details, and
  uploading is a moderator tool, not part of what users get.
- **Content rating:** answer **Yes** to "users can interact or exchange
  content" and "users can share content". Answer No to violence, gambling
  and the rest.
- **Target audience:** **18 and over** only (the privacy policy says the
  app is not intended for anyone under 18). Answer No to "appeals to
  children".
- **Government apps, Financial features, Health:** No.
