#!/bin/sh
# Stops a build that has no real AdMob app id. Google's SDK crashes the app at
# launch without one, so better to hear about it here.
#
# Dev and staging carry Google's sample id. Production's is a placeholder in
# ios/Flutter/Prod.xcconfig until the real one is filled in.
if ! echo "$GAD_APP_ID" | grep -Eq '^ca-app-pub-[0-9]{16}~[0-9]{10}$'; then
  echo "error: The AdMob app id is not set for $CONFIGURATION. Put the real one in GAD_APP_ID, in ios/Flutter/Prod.xcconfig (now: '$GAD_APP_ID')."
  exit 1
fi
