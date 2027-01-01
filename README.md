# Forpost

A mail window for World of Warcraft: Forever, made for a controller. Letters are sorted by kind, everything is taken with
one button, and sending needs no scrolling. A mouse and keyboard work just as well.

> **Built with generative AI.** Forpost's code, art and docs were made with generative AI, directed and tested in the game
> by Axios Moirai. If something doesn't work, please [open an issue](https://github.com/AxiosMoirai/Forpost/issues) and
> say what happened. `/forpost log` in the chat shows the last things Forpost did, which helps.

**[Download the latest version](https://github.com/AxiosMoirai/Forpost/releases/latest)** · [How to install](#install)

![The Inbox tab, with letters sorted into sold, bought and players](docs/images/inbox.png)

## What it does

- **Inbox.** Sold, bought and unsold auctions, letters from players and the rest, each in its own category. One button takes
  everything that is free. Letters that ask for payment and letters from Game Masters always wait for you.
- **Letters.** Reply, forward, send back, use the text again, or link an item from a letter in the chat.
- **Send.** Pick a name, items from your bags or a whole kind of item, money and a message. More than twelve items go as
  several letters. Sets keep what you often send together, and items you mark are never attached by themselves.
- **Names.** Your own characters, recent and pinned names, contacts with notes, friends, guild, and people you met.
- **History, Characters, Requests, Search.** What you took and sent, the mail waiting on your other characters, asking one
  character for what another carries, and finding letters by sender, subject or item.
- **On-screen keyboard** for names and messages.
- **Works beside other addons.** Where another mail addon already does a job, Forpost can leave it alone and says which addon it is.

## Pictures

<table>
<tr>
<td width="50%" valign="top"><a href="docs/images/letter.png"><img src="docs/images/letter.png" alt="An open letter with money and four items"></a><br><b>Letters.</b> Take what is inside, reply, send back, forward, or use the text again.</td>
<td width="50%" valign="top"><a href="docs/images/send-by-type.png"><img src="docs/images/send-by-type.png" alt="The Send tab, with whole kinds of items to attach at once"></a><br><b>Send by type.</b> Attach all your cloth, or a set of your own, with one press.</td>
</tr>
<tr>
<td width="50%" valign="top"><a href="docs/images/send-to.png"><img src="docs/images/send-to.png" alt="Choosing who a letter is for"></a><br><b>Names.</b> Your characters, people you met and friends, without typing. Other players' names are blurred here.</td>
<td width="50%" valign="top"><a href="docs/images/requests.png"><img src="docs/images/requests.png" alt="The Requests tab, with what other characters carry"></a><br><b>Requests.</b> See what your other characters carry, and ask for it.</td>
</tr>
<tr>
<td width="50%" valign="top"><a href="docs/images/search.png"><img src="docs/images/search.png" alt="The Search tab with results from this mailbox and sent mail"></a><br><b>Search.</b> Find letters and sent mail by sender, subject or item.</td>
<td width="50%" valign="top"><a href="docs/images/forfig.png"><img src="docs/images/forfig.png" alt="The Forfig settings page"></a><br><b>Forfig.</b> One settings page for all our addons, once you have two of them.</td>
</tr>
</table>

## Install

1. Download `Forpost-<version>.zip` from the [latest release](https://github.com/AxiosMoirai/Forpost/releases/latest). You
   don't need the "Source code" files there.
2. Close the game.
3. Unpack the zip into `World of Warcraft\_forever_\Interface\AddOns`. You should end up with `AddOns\Forpost\Forpost.toc`.
4. Start the game and open a mailbox.

To update, delete the old `Forpost` folder in `AddOns` first, then do the same again. Your settings are kept.

## Controls

| Button | Does |
| --- | --- |
| D-pad | Move between letters, items and names. Left from the first column goes to the categories and Options |
| A (Cross) | Open a letter; in an open letter, take what you are on; on Send, attach or take off |
| X (Square) | Take the letter you are on, the ticked ones, or a whole category. On Send, send the letter |
| Y (Triangle) | Tick letters; link an item of an open letter in the chat; on Send, attach all of the same item |
| B (Circle) | Back, close |
| Bumpers | Previous or next tab |
| Triggers | Previous or next category. Options can swap these with the bumpers |
| Right stick, left and right | Turn the page, also in Options |
| Right stick, up and down | Jump to the next or previous heading, for example from your characters to your guild |
| Right stick, pressed | Compare gear with what you wear |
| Menu (Options) | Options |
| View (Select) | Move between the mailbox and your bags |

The hints along the bottom of the window always show what the buttons do where you are, with the icons of your controller.
It works in both of the game's interfaces (Options > Gamepad > Enable Gamepad UI).

## Settings and the Forfig button

With Forpost alone, its options open from the Forpost button at the minimap (off at first), the game's list of addons there,
or `/forpost`. With two or more of Axios Moirai's addons (Forvender, Forpost, Forguard), there is one gear button at the
minimap instead, called **Forfig**. It opens one page for all of them: themes, borders and controller buttons set once for
every addon, and a group for each addon's own settings.

At a mailbox the options open inside the mail window: press the Options button of the controller there.

## Chat commands

| Command | What it does |
| --- | --- |
| `/forpost` or `/forpost options` | Opens or closes the options |
| `/forpost off` | Gives the game's own mail window back |
| `/forpost on` | Brings Forpost back |
| `/forpost reset` | Puts the window back in its place, at its normal size |
| `/forpost log` | Shows the last things Forpost did, for a bug report |
| `/forfig` | Opens the Forfig page. Only with two or more of Axios Moirai's addons on |

`/fp` is short for `/forpost`. It is left out if another addon already uses it.

## Works with other addons

You don't need any of these. They only matter while they are installed and turned on. Each has a switch under Options >
Other addons.

| Addon | What happens |
| --- | --- |
| Forvender, Forguard | Share one settings page with Forpost, see above |
| Controller Forever | Its bags and Forpost keep clear of each other. A theme can follow the look you set there |
| Forever Profiteer | Its item picks and send buttons are inside Forpost, instead of floating beside the window |
| Posty Forever | Forpost lists the names it knows. A button copies its names, pins, notes and sent mail into Forpost |
| Another addon with a mail window of its own | Forpost steps aside and says so |

## Good to know

- Letters that ask for payment can't be sent at the moment, because the game has cash on delivery turned off.
- The game tells addons a friend's character only while that friend is online, so the list of friends' characters starts empty
  and fills up over time. No BattleTags or real names are saved.

## For developers

[docs/DEVELOPING.md](docs/DEVELOPING.md) describes how the parts fit together. The tests run outside the game and need Lua
5.1:

```sh
lua5.1 tests/run.lua
```

`tools/preview.py` draws the window as a web page. It needs Python 3 with `lupa`, `numpy` and `Pillow`.

## Credits

These addons are worth a look:

- [Controller Forever](https://www.curseforge.com/wow/addons/controllerforever) makes the whole game feel at home on a
  controller. The console look of Forpost started there.
- Posty Forever and MailPad showed how much more a mailbox can do.
- [Forever Profiteer](https://foreverprofiteer.com) knows what your items are worth.

Thank you to their authors. Forpost is a separate fan project: it is not made or endorsed by them or by Blizzard
Entertainment, and the addon contains no code or art from any of them.

## License

[MIT](LICENSE): use, change and share it as you like, as long as the copyright notice stays with it. The screenshots show
Blizzard's art, which this license does not cover.
