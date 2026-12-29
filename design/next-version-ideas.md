# Ideas and to-dos for the next version

Bill's list. Nothing here is started until Bill picks it. Started 2026-12-27.

## Ideas

1. **Link from each photo's chat to its place's chat.** On a photo's page
   (the photo's own comments), add a link to the chat for the place it was
   taken at, for example "Vasona Lake chat".
2. **Threads in chats.** Let people reply to one message, with the replies
   grouped under it, instead of everything in one long list.
   - Cost note: showing a thread reads its replies from the database. That's
     a small cost, and it's only paid when someone opens a thread.
3. **Search in chats.** A search box with two choices: this chat, or all
   chats.
   - Cost note: the database can't search text by itself. Searching only the
     messages already loaded on the phone is free. Searching every chat needs
     either a lot of reads or a paid search service. Measure the cost and
     choose before building it.

## Already on dev (goes out with the next version)

- The phone carousel scrolls as one page, with the large photo full width
  (4fad897).
- The iPhone ads never read the phone's location (a47228e).

## To do with the next release

- **App Store description:** change "There are no ads" to "Ads are
  non-personalized" (only possible with a new version).
- **App Store promotional text:** check it in App Store Connect. It can be
  changed at any time.
- **Release notes ("What's new")** for the version.
- **After release:** switch the iPhone ads on (Android ads can go on any time).

## Later, not this version

- Letting other people take and upload photos. There's a checklist to go
  through first (store texts, location, cost limits, moderation, legal); ask
  Claude for it.
