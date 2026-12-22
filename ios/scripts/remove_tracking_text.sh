#!/bin/sh
# Takes Apple's "allow tracking" text (NSUserTrackingUsageDescription) out of
# the built app when TRACKING_TEXT_IN_APP is NO, as ios/Flutter/Prod.xcconfig
# sets it.
#
# The store apps never ask to track: the AdMob account has no IDFA explainer
# message, which is what makes Google's consent SDK show Apple's prompt. And
# App Store Connect turns away a build carrying the text unless App Privacy
# says the app tracks.
#
# Dev and staging keep the text. They use Google's sample AdMob app id, which
# shows US users an IDFA explainer and then Apple's prompt, and without the
# text iOS shuts the app down at that moment.
#
# If an IDFA explainer message is ever published in AdMob for the store apps,
# remove TRACKING_TEXT_IN_APP = NO from Prod.xcconfig first, for that reason.
[ "$TRACKING_TEXT_IN_APP" = "NO" ] || exit 0

plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
/usr/libexec/PlistBuddy -c "Delete :NSUserTrackingUsageDescription" "$plist" \
  2>/dev/null
if /usr/libexec/PlistBuddy -c "Print :NSUserTrackingUsageDescription" \
    "$plist" >/dev/null 2>&1; then
  echo "error: NSUserTrackingUsageDescription is still in $plist."
  exit 1
fi
echo "No tracking text in $plist."
