# Grudges and Hunters

Treat people badly enough and they remember: some only hold a grudge; the powerful put a price on your head.

## Hostility

A contact **holds a grudge** when his Favor is −25 or worse. Grudges don't drift back past −25 on their own.

A grudge-holder can **hire hunters** only if he has real power: **lords, viziers, castellans, guildmasters, fences and thief-takers** with at least 10 Influence, or anyone else with **Influence 50+**. A prior or herbalist with a grudge just hates you quietly; a [Pardon](#getting-out-of-it) can still settle it.

## Bounties and warrants

```mermaid
sequenceDiagram
    participant H as Grudge-holder
    participant You as Your company
    H->>H: about 1.5 percent a day (Vindictive ×2)<br/>one bounty in the world at a time, 10+ days apart
    H-->>You: A warning, X has put a price on your head
    Note over You: 3–5 days later, on the road
    H->>You: Hunters ambush you, led by a named champion
    alt You fight and win
        You->>H: Their writ drops, the warrant lapses 30 days,<br/>the issuer loses 5 Influence, next time, a new champion
    else You pay the warrant
        You->>H: Hunters leave (honorable champions won't take money)
    end
```

- **The warrant** is worth 400 + 10 × the issuer's Influence crowns, and is carried by a **named champion** (a hedge knight, swordmaster or master archer, made a champion with that name). The same champion comes back each strike until you cut him down.
- **Strikes grow heavier:** 90%, 110%, then 130% strength. A thief, killer on the run or manhunter in the company knows how hunters work: −15%.
- **Honorable champions** (one in four) can't be paid off.
- **The rival company:** a contact close to the [rival company](The-Living-World.md#the-rival-company) hires it as his hunters.

![Bounty hunters on the road](images/hunters.jpg)

## Getting out of it

| Way out | How |
|---|---|
| **Pardon** | A friend, ally or kinsman of the grudge-holder talks him out of it (Standing +40, Influence 45, 12 Favor, 300 crowns). If your contact knows several people with grudges, whoever put a price on your head comes first. The bounty is called off, any hunters on their way are recalled, and the grudge-holder's Favor rises to −10 |
| **Show the [Hunter's Writ](Gifts-Loot-and-Items.md#papers-taken-from-the-dead) to his liege** | The next Pardon for that grudge costs half |
| **Sell the writ back to him** | He pays 200–400 crowns, lifts the bounty, and sends no hunters for 60 days |
| **Sell the writ to his rival** | He loses 8 Influence; the rival thinks better of you |
| **Beat the hunters** | The warrant lapses for 30 days (any ambush pauses that contact's hunters for 30 days, beaten or paid off) |
| **Invoke someone's name** | Doesn't stop hunters, but gets you out of trouble with lawmen. See [People You Bring](People-You-Bring.md#invoke-a-name) |
