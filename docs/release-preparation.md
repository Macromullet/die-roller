# Roll Room release preparation

Version 1.0, build 1. Bundle identifier: `com.centerofnothing.dieroller`.
Initial release: free, iPhone only. D20 is deferred under GitHub issue #7.

Release archive built successfully at `/tmp/RollRoom-1.0.xcarchive`.
Verified packaged display name, AppIcon, iPhone device family, motion usage
description, and non-exempt encryption declaration. Minimum iOS version is 27.2;
confirm the intended audience and App Store SDK acceptance before submission.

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
- Capture App Store screenshots from the final build.
- Set the price to Free in the existing App Store Connect app record.
- Complete privacy, age rating, rights, review contact, and territory questions.
- Disable iOS-app availability on Apple silicon Macs for this initial launch.
- Test through TestFlight; after adding the in-app privacy link, increment the
  build number, archive, validate, and upload the updated build before review.
- Submit for review with manual release selected.

The user confirmed validation and upload of version 1.0 (1). Processing and
TestFlight installation have not yet been verified. No App Review submission
or public release has been confirmed.
