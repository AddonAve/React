**React** is a Windower addon that reacts to different situations. This addon has been modified from it's original version written by Sammeh.
See the Updates section for the **Addon Ave modification**.

# Features

- The special reaction verb "turnaround" will simply face same direction as the [actor] in the ready phase.
- The special reaction verb "facemob" will simply face the same direction as the [actor] in the complete phase.
- The "runaway" and "runto" parameters would be the yalms to run away from or run close to.
- Default is to run within 2 yalms of target (runto) and 30 yalms away if you don't specify.
- To cancel a `runaway` or `runto` command, use //react stoprun.
- Monster 1 hours have no `readying` so you can only react to a `complete`.
- Use `$ACTORID` in a reaction to pass the ID of the actor who performed the action to another Lua script.
- The default `complete` command is `gs c update`.
- To react to your own Healing or Enhancing Magic, use your character's name as the actor. Replace `player` with your name in this example.
  + `//react add "player" "Protect V" ready "input /equip ring1 'Sheltered Ring'"`

React can react to the following events:
- [actor] begins casting [action]
- [actor] readies [action]
- [actor] finishes casting [action]
- [actor] finishes ready [move]
 
To create an action:
- //react add "actor" "action" ready "reaction" (during ready phase)
- //react add "actor" "action" complete "reaction" (after ready phase)
 
To list actions for an actor:
- //react list "actor"
 
To remove an action:
- //react remove "actor" "action"
 
Reactions are job specific and are saved in a file within the React directory called react_[JOB].lua
 
# Examples

Warder of Courage uses an SP roughly 60 seconds after previous move wears off - so can create a timer based on that.
//react add "Warder of Courage" "Benediction" Complete "timers create \"Next Ready Move:\" 60 down"
//react add "Tyrannotaur" "Mortal Ray" ready "turnaround"
//react add "Tyrannotaur" "Mortal Ray" complete "facemob"
 
Add in MEVA Gear for evading status debuffs:
//react add "Quetzalcoatl" "Cyclone Wing" ready "gs equip sets.meva"
 
Use an item:
//react add "Warder of Courage" "Soul Voice" complete "input /item \"Charm Buffer\" [me]"
 
Healing or Enhancing Magic:
//react add yourplayername "Cure V" ready "gs equip sets.CurePotencyRecieved"
//react add yourplayername "Protect V" ready "gs equip sets.Protect"
//react add yourplayername "Refresh II" ready "gs equip sets.RefreshPotencyRecieved"
//react add yourplayername "Phalanx II" ready "gs equip sets.PhalanxRecieved"
//react add yourplayername "Cursna" ready "gs equip sets.CursnaPotencyRecieved"
 
Pet Reactions:
//react add Onychophora "Psyche Suction" ready "input /pet Heel [me]" 
 
Run a Script:
//react add MobName "action" ready "exec scriptname"
 
Runaway from a bad WS:
//react add "Glassy Craver" "View Sync" ready "runaway 25"
//react add "Glassy Craver" "View Sync" complete "runto 21"

# Commands

List commands: //react help

| Command | Action |
| - | - |
| //react [on/off] | Turn React on or off
| //react add | Add a reaction to an ability
| //react list | List abilities per target
| //react remove | Remove action or reaction from a target
| //react debugmode | Print to console all moves capable of reacting
| //react chatlog | Show or hide chat log messages

# Updates

Version 2.0.0 - **Addon Ave modification**
- Added a help panel.
- Unclaimed mobs trigger reactions when their action targets you or a party member.

Version 1.8.0 - **Addon Ave modification**
- Added //react [on/off].
- Only reacts to targets that are claimed by party or self.