---
name: social-media-posts
description: >
  Dunholm social media posts: comic-style pixel-art graphics drawn in code, post texts, Play links
  with UTM, and scheduling through Upload-Post. Use when asked for new posts, a post series,
  marketing graphics or comics, or to schedule, move or check posts on the Facebook page.
---

# Social media posts

A post is one 4:5 comic page (3–4 panels) about life in the castle, plus a short text and the Play
link. Every page shows at least one real frame from the game, so the ad promises only what the
game has. `CLAUDE.md` rules apply here too: graphics only in code, colours only from `Palette`,
determinism, no AI-generated art.

## Steps

1. **Read the series so far.** `build/marketing/posts.md` (or its copy on Google Drive, see
   Archive) and the queue (`list_scheduled` in Upload-Post). Done when you know the last post
   number, its date, and which ages and features the past posts already covered.
2. **Propose stories, then wait.** One story per post: a few panels, a title, captions and speech
   bubbles, which panel is from the game, the date and the post text. Pick themes from the ages
   (Age I palisade up to the Age IV fortress) and from features already on `main`
   (`git log origin/main`), never from unmerged work. Done when the owner accepts the list; on
   changes, propose again.
3. **Render.** Get the generator (Archive), put it in `build/marketing/comic.gd` (that folder is
   git-ignored), add one `_comic_*` function per story and its texts in `TEXT` (`en` and `pl`),
   and run from the project folder, night pass first:
   `godot --path . --script res://comic.gd -- --hour=22 --stills --night --lang=en`, then
   `... -- --hour=12 --stills --lang=en`. Open every PNG and fix overlapping bubbles, tails that
   point at nothing, and figures cut by the frame. Done when each page passes the checklist in
   Style.
4. **Show, then schedule.** Send the images and texts to the owner. After a clear yes, schedule
   per Scheduling. Done when `list_scheduled` shows every post at its date.
5. **Archive.** Upload the PNGs, the updated `posts.md` and the generator to the Drive folder.
   Done when the folder holds every file of the series.

## Style

The reference is the ad clips on Drive (`dunholm_ad_4x5.mp4`, `dunholm_ad_9x16.mp4`) and the
earlier posts: a dark title-art sky, the DUNHOLM logo, yellow pixel text.

- **Page:** 360×450 drawn, saved ×3 (1080×1350). Title-art background dimmed by 0.55, logo at the
  top, the episode title in `Palette.FIRE[3]` at scale 2, "Free on Google Play" at the bottom.
- **Panels:** a 2×2 grid, or one wide panel over two. Frame: drop shadow, 2 px
  `TITLE_STONE[3]`, 1 px `SHADOW`.
- **Game frames:** shots of bot castle seed 19 (`AGE_BOTS` for ages, `_battle_bot` for the siege).
  Zoom 1 shows a whole castle; zoom 2–3 is for action (ram at the gate, squads at the keep).
  Night shots come from the `--night` pass.
- **Drawn scenes:** at half resolution, shown ×2, so one pixel matches a zoom-2 game frame.
  Figures are the 11×20 `FIGURE` pattern with a colour set per role (peasant, mason, crossbowman,
  merchant, guard, lord), drawn ×2 with a prop. Reuse game art where it exists:
  `PortraitArt.ruler_image` for the lord's close-up, `FairWheel` for the Ruler's Gift.
- **Text:** captions are yellow boxes (`FIRE[3]`, dark text) in a panel corner; speech is a white
  bubble (`INK`, `SHADOW` outline) with a tail to the speaker's head; sound effects are a starburst
  with large text (`TOK!`, `BUM!`). Upper case font of the game, at most two lines per bubble.

Checklist per page: one game frame or more; every bubble tail ends at a head; no text over a face;
no colour outside `Palette`; the title fits in 340 px.

## Post text

- English for the Facebook page (its audience so far); Polish versions only on request.
- Two or three short lines, one or two emoji, a question that invites comments when it fits.
- Last line: the Play link with
  `referrer=utm_source%3Dfacebook%26utm_medium%3Dsocial%26utm_campaign%3Dpost<N>`, where `<N>`
  is the post number.
- Only features that are in the released game; no prices, odds or promises of future content.

## Scheduling

- Cadence: every 2 days at 18:00 `Europe/Warsaw`, continuing after the last scheduled post.
- Upload-Post cannot read local files. For each image: `create_media_upload`, PUT the bytes with
  `curl -X PUT -H "Content-Type: image/png" --data-binary @file "<upload_url>"`,
  `complete_media_upload`, then `upload_photos` with the `media_url`, `platforms: ["facebook"]`,
  `scheduledDate`, `timezone` and `facebookPageId` (from `get_facebook_pages`).
- At most 3 uploads may be pending at once: complete each before creating the fourth.
- The free plan allows 10 posts a month. When `upload_photos` reports the limit, stop, tell the
  owner which posts are not scheduled, and do not retry until they upgrade or the month turns.

## Archive

Google Drive, folder `posty_komiksy` inside the owner's Castle Defender folder (find it with
`search_files`, title `posty_komiksy`). It holds the PNGs, `posts.md` and the generator as
`comic.gd.txt` (rename to `.gd` after download). Add each new series there, keeping old files.
