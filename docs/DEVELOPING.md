# Forpost: how it is put together

Started from the code of our vendor window, [Forvender](https://github.com/AxiosMoirai/Forvender) (Core, Themes, Theme, UI, Borders, Mirror, Skin, Layout, Bags, Input, Options, TooltipDock, Art).
A fix there may be needed here too.

- `Main.lua` puts our window over the game's MailFrame, which stays open but tiny and invisible: hiding it ends the visit.
- `Window.lua` is the frame, the column and the focus. `ns:AddTab` describes what a tab has to bring.
- `Kit.lua` flows items over pages (tiles, list, names). `Panel.lua` is the box on the right.
- The right stick: `Input.lua` listens to it only while `Input:UsesStick()` says that what has the controller has more than one page or heading, and lets it through otherwise, so it turns the camera. It sends NEXT and PREV (headings), NEXTPAGE and PREVPAGE. `Layout.Jump` finds the place, `flow:Jump` goes there. A page of its own with a `flow` also needs `Typing()`.
- `Mail.lua` reads letters, sorts them into kinds and empties them (`ns.Taker`). `Draft.lua` is the letter being written.
- `People.lua` gathers names. `Modules/MailPartners.lua` is everything about other addons; its rules are at the end of this page.
- `Modules/Forward.lua` empties a letter into the bags and puts the same things on a new one. `ns.Returner` (Mail.lua) sends ticked letters back.
- `Modules/Characters.lua` keeps each character's mailbox in `ForpostDB.mailboxes` at every visit. No item choices by auction prices: the author doesn't want auction data in here.
- The inbox column: "Leaving soon" and "Clear empty" show only when there is something for them and nothing is ticked (no room otherwise). `ns.Returner:Start(list, true)` deletes instead of returning, with a fresh look before each letter.
- Own sets (`ForpostDB.sets`, for the whole account, at most 8) are in `Modules/Send.lua`: items by id, and types attached as a whole by type.
- `Modules/Search.lua` is the Search tab, a page of its own over `Mail:Letters()` and `Characters:Boxes()`. Letters' own words are not searched: asking for them marks them as read.
- `Modules/Met.lua` writes down who you were grouped with, traded or whispered with. Those names never count as known in `People:Knows`, so a letter with money still asks.
- Notes on people are in `ForpostDB.notes`, the name a type or set goes to in `ForpostDB.goesTo`. The page that asks for a line of text is `Modules/Question.lua`.
- `Modules/Requests.lua`: `ForpostDB.carried` is what each character carries (written down when a mailbox closes and on logout), `ForpostDB.asked` what was asked for. SENT crosses it off. Bags only, no bank.
- `Modules/Professions.lua` keeps each character's skills in `ForpostDB.people[name].skills` and names the best one for a type.
- `rest` in Mail.lua calls CheckInbox once letters left and more are waiting, at most as often as the game allows.
- `Modules/PostyCopy.lua` copies Posty's data into ours on a button press (Options, Other addons). It reads memory only; each part is protected by itself. Contacts from it are in `ForpostDB.contacts`.
- `Modules/Sent.lua`: `ForpostDB.sentMail`, what all characters sent. Letters noted by two addons within 5 seconds count once.
- `Modules/Trades.lua` uses the game setting BlockTrades and keeps the player's own value in `ForpostDB.tradeSetting`, to undo ours after a crash.
- `Modules/Petitions.lua` takes PETITION_SHOW off the game's own window while a mailbox is open, and gives it back.
- Whose character it is (option friendOwners): `accountName` is a stand-in the game turns into a name on screen only. Never save, print or log it.
- `Modules/Friends.lua` keeps characters of Battle.net friends without BattleTag or name. The game gives a character only while the friend is online. Those on the other faction are listed gray (`blocked`) and never count as known. Players report that mail doesn't cross factions in Forever; Blizzard hasn't said. `/forpost log` ends with counts only. `Modules/Never.lua`: items no type, set or request takes.
- Never open a chat box or call InsertLink from here: Controller Forever's notes say that makes the game block the controller until a reload. A link goes into a chat box that is open already, or out as a line of its own.
- A tab can have `Back()` (true when it handled Circle) and `Leave()` (the word for it). `window:FocusOn(key)` puts the focus on an item after a redraw.
- Look and button settings are shared with our other addons while `follow` is on (Core.lua): `Shared/`, joined in `Together.lua`. Those two files are the same in every addon of ours and are changed for all of them at once, never here alone. `HANDOVER.md`, which their comments mention, is a working note that is not in this repository; `Together.lua` shows what an addon passes along.

`/forpost log` shows what the addon did last and how long it took. The stand-in client gives sizes back a hair small, like the game.

Check: `lua5.1 tests/run.lua`. Pictures: `python3 tools/preview.py <mode> forever out.html`, modes in `tests/preview.lua`.

## Only the game can tell
- Whether anything is blocked in the gamepad UI when our window opens, takes or sends mail.
- Where focus goes when Controller Forever's X in the bags puts an item on the letter.
- Whether typing works with the controller, and whether A and B reach us while a text box has the keyboard.
- The kinds of auction letters: subjects and invoice types on WoW Forever.
- When the game removes an emptied letter by itself. We believe: without words and never opened. `sweeper` in Mail.lua clears the opened ones.
- Whether part of a stack can be put straight on a letter (forwarding something that was added to a stack you had).
- Whether many empty letters can be deleted one after another without the game refusing some.
- Whether the rest of a full mailbox comes by itself, and whether asking for it works.
- What names look like in group, trade and whisper events, and whether any are kept secret from addons.
- Whether the bags can still be read at logout, and whether several split stacks go on one letter in a row (Requests).
- Whether BlockTrades can be set in the gamepad UI and in combat, and whether a chat line with an item link goes out from a button press.
- What Battle.net tells about friends' characters (perhaps only first names).
- Whether the letter ids hold while many letters leave quickly.

## Not in yet
Simple layout, requests for things in a bank.

## Rules for living with the game's mail window and other addons
1. Keep the game's MailFrame open underneath. Hiding it runs `CloseMail()` and ends the visit.
2. Call `SendMail`, `TakeInboxMoney`, `TakeInboxItem` and `ReturnInboxItem` as globals at the moment of use, never through a local saved at load. Other addons replace or listen to them.
3. A send can end without an event: Posty Forever's or the game's own question can be cancelled. Never lock the Send button until an event comes, and keep the letter as written until MAIL_SEND_SUCCESS.
4. The game's questions open on layer DIALOG. Our window sits below it, and gives up the controller while one is up.
5. Mirror the game's letter (`HasSendMailItem`, `GetSendMailItem` on MAIL_SEND_INFO_UPDATE), don't keep our own list. Items attached from other addons' bags then show up by themselves.
6. `SetSendMailShowing(true)` on the Send page, false when leaving it.
7. Don't write to the game's mail frames in the gamepad UI.
8. Don't trust the item count from `GetInboxHeaderInfo`. Check each slot with `HasInboxItem` or `GetInboxItem`.
9. Skip pay-on-delivery and Game Master letters when collecting, wait on `C_Mail.IsCommandPending()`, and stop when the bags are full.
