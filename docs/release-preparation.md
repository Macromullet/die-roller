# Roll Room release preparation

Release candidate: version 1.0, build 2. Bundle identifier: `com.centerofnothing.dieroller`.
Initial release: free, iPhone only. D20 is deferred under GitHub issue #7.

The previously uploaded build 1 predates the in-app privacy link. Build 2 includes
that link. Official release archives must be built from a clean, up-to-date `main`
checkout after the release PR merges; do not submit an archive from the PR branch.
The existing `/tmp/RollRoom-1.0.xcarchive` is build 1 and must not be reused.

Build 2 validation: 124 native tests pass and the iPhone build succeeds. Minimum
iOS version remains 27.2. The owner's build 1 validation/upload succeeded;
build 2 still needs archive validation and upload after merge.

## Store copy draft

Name: Roll Room (app record created in App Store Connect)

Subtitle: Your pocket dice tray

Turn your iPhone into a beautifully rendered dice tray. Roll ivory dice across
felt in a polished wooden box, or enter Interactive mode and make the phone
itself the box.

Tap to roll in Classic mode. In Interactive mode, tilt, shake, or swipe to move
the dice. Tap the tray to reveal the controls when you need them.

Choose D6, D8, D10, D12, or colored dice, with one to five dice per roll. See
numbered totals and your recent rolls. Enjoy the tray in portrait or landscape.

No account, ads, or in-app purchases.

Keywords: dice,roller,tabletop,board,game,d6,d8,d10,d12,physics,tray

## Support and privacy URLs

After this branch merges to main, use:

- Support: https://github.com/Macromullet/die-roller/blob/main/SUPPORT.md
- Privacy: https://github.com/Macromullet/die-roller/blob/main/PRIVACY.md

The policy distinguishes native in-memory history from the reference web app's
browser storage and describes GitHub hosting/support separately. A public support
email is support@centerofnothing.com, confirmed working by the owner. GitHub
Issues are available for public bug reports.

## Remaining submission work

- Publish the updated support contact and confirm both GitHub URLs work.
- The current source includes Privacy Policy in the Classic footer and Interactive
  options menu, opening the public GitHub policy. Upload an updated build to
  include this change; the previously uploaded build 1 predates it.
- Four real 1320 × 2868 JPEG screenshots are in `docs/app-store/screenshots/`;
  review and upload them in numbered order. They show the UI with the privacy link.
- Set the price to Free in the existing App Store Connect app record.
- Complete privacy, age rating, rights, review contact, and territory questions.
- Disable iOS-app availability on Apple silicon Macs for this initial launch.
- After merge, archive version 1.0 (2) from main, validate, upload, and test it
  through TestFlight before selecting that build for review.
- Submit for review with manual release selected.

The user confirmed validation and upload of version 1.0 (1). Processing and
TestFlight installation have not yet been verified. No App Review submission
or public release has been confirmed.

## Review notes to paste

No account or login is required. In Classic mode, choose a dice type and count,
then tap Roll dice. Interactive mode uses the physical iPhone's motion sensors:
lay the phone face-up, then tilt or shake it. Swipe across dice to push them.
Tap the tray to reveal controls and Exit. Motion cannot be fully tested in a
simulator. Privacy Policy is available at the bottom of the Classic screen and
in the Interactive options menu. Version 1.0 intentionally omits D20.

## App Store Connect handoff

App record: https://appstoreconnect.apple.com/apps/6844763866

Use the description, subtitle, keywords, support URL, and privacy URL above.
Choose Free pricing and manual release after approval. Select build 1.0 (2)
once processing completes. Enter the owner's review contact name, phone number,
and email; these are separate from the public support address. Complete the
age-rating and content-rights questionnaires based on the app's actual content.
The app itself has no tracking or analytics and sends no roll or motion data;
review Apple's privacy questionnaire, including its optional support-contact
exception, against the published policy. Do not claim unverified accessibility
support. Confirm territory choices and any required account agreements directly
in App Store Connect before Add for Review / Submit to App Review.

Reference: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app
