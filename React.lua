_addon.name = 'React'
_addon.author = 'Sammeh, modified by Addon Ave'
_addon.version = '2.0.0'
_addon.commands = {'react'}

require('actions')
require('chat')
require('logger')
require('pack')
require('sets')
require('strings')
require('tables')
files = require('files')
res = require('resources')

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

-- Runtime movement state (Do Not Edit)
autorun = 0

-- Change default color
chatcolor = 2

-- 1 = On, 0 = Off
react_enabled = 1

-- Performance optimizations
local next_prerender = 0
local prerender_interval = 0.10

local last_run_angle = nil
local movement_angle_threshold = 0.05

local party_cache = {}
local next_party_cache = 0
local party_cache_interval = 2.0

local reaction_cooldowns = {}
local reaction_cooldown_time = 0.5

local valid_categories = S{4,7,8,11}

if windower.ffxi.get_player() then 
self = windower.ffxi.get_player()

custom_reactions_file = files.new('react_'..self.main_job..'.lua')

if custom_reactions_file:exists() then
windower.add_to_chat(chatcolor, "React: Loading File: react_" .. self.main_job .. ".lua")
else
windower.add_to_chat(chatcolor, "React: New job detected, Creating file: react_" .. self.main_job .. ".lua")
custom_reactions = {}
custom_reactions_file:write('return ' .. T(custom_reactions):tovstring())
end
custom_reactions = require('react_'..self.main_job)
end

local function action_targets_self_or_party(act, player)
if not act or not act.targets then
return false
end

for _, target in ipairs(act.targets) do
if target and target.id then
if player and target.id == player.id then
return true
end
if party_cache[target.id] then
return true
end
end
end

return false
end

local function update_party_cache()
local now = os.clock()
if now < next_party_cache then
return
end

next_party_cache = now + party_cache_interval
party_cache = {}

local party = windower.ffxi.get_party()
for _, member in pairs(party) do
if type(member) == "table" and member.mob and member.mob.id then
party_cache[member.mob.id] = true
end
end
end

function addaction(args)
local monster = args[1]
local monster_action = args[2]
local monster_reactiontype = args[3]
if monster_reactiontype:lower() ~= "ready" and monster_reactiontype:lower() ~= "complete" then
windower.add_to_chat(2,"Error: You didn't specify the Action Type as 'Ready' or 'Complete'")
return
end
local monster_reaction = args[4]
if custom_reactions[monster] then
if custom_reactions[monster][monster_action] then
current_ready_reaction = custom_reactions[monster][monster_action].ready_reaction or nil
current_complete_reaction = custom_reactions[monster][monster_action].complete_reaction or nil
if monster_reactiontype:lower() == "ready" then
custom_reactions[monster][monster_action] = {ready_reaction=monster_reaction, complete_reaction=current_complete_reaction}
elseif monster_reactiontype:lower() == "complete" then
custom_reactions[monster][monster_action] = {complete_reaction=monster_reaction, ready_reaction=current_ready_reaction}
end
else 
custom_reactions[monster][monster_action] = {}
if monster_reactiontype:lower() == "ready" then
custom_reactions[monster][monster_action] = {ready_reaction=monster_reaction, complete_reaction=""}
elseif monster_reactiontype:lower() == "complete" then
custom_reactions[monster][monster_action] = {complete_reaction=monster_reaction, ready_reaction=""}
end
end
else 
custom_reactions[monster] = {}
if custom_reactions[monster][monster_action] then
current_ready_reaction = custom_reactions[monster][monster_action].ready_reaction or nil
current_complete_reaction = custom_reactions[monster][monster_action].reaction or nil
if monster_reactiontype:lower() == "ready" then
custom_reactions[monster][monster_action] = {ready_reaction=monster_reaction, complete_reaction=current_complete_reaction}
elseif monster_reactiontype:lower() == "complete" then
custom_reactions[monster][monster_action] = {complete_reaction=monster_reaction, ready_reaction=current_ready_reaction}
end
else 
custom_reactions[monster][monster_action] = {}
if monster_reactiontype:lower() == "ready" then
custom_reactions[monster][monster_action] = {ready_reaction=monster_reaction, complete_reaction=""}
elseif monster_reactiontype:lower() == "complete" then
custom_reactions[monster][monster_action] = {complete_reaction=monster_reaction, ready_reaction=""}
end
end
end
custom_reactions_file:write('return ' .. T(custom_reactions):tovstring())
end

function listaction(args)
local monster = args[1]
if custom_reactions[monster] then
for index,value in pairs(custom_reactions[monster]) do
windower.add_to_chat(2,'Action:'..index..' Readies Reaction:'..value.ready_reaction..' Complete Reaction:'..value.complete_reaction)
end
else
windower.add_to_chat(2,"No Monster found to list actions for:"..monster)
end
end

function removeaction(args)
local monster = args[1]
local monster_action = args[2]
if custom_reactions[monster][monster_action] then
windower.add_to_chat(chatcolor,"Removed Reactions for:"..monster_action)
custom_reactions[monster][monster_action] = nil
else
windower.add_to_chat(chatcolor,"Could not find Action to Remove:"..monster_action)
end
custom_reactions_file:write('return ' .. T(custom_reactions):tovstring())
end

windower.register_event('action', function(act)
-- Global master toggle
if react_enabled == 0 then return end

if not act or not valid_categories:contains(act.category) then
return
end

update_party_cache()

local actor = windower.ffxi.get_mob_by_id(act.actor_id)
local self = windower.ffxi.get_player()
local target_count = act.target_count 
local category = act.category  
local param = act.param
local recast = act.recast  
local targets = act.targets or {}
local primarytarget = targets[1] and targets[1].id and windower.ffxi.get_mob_by_id(targets[1].id) or nil
local valid_target = act.valid_target

-- Reacts if the actor is claimed by self/party OR if the action targets self/party
if actor and actor.is_npc and self and actor.name ~= self.name then
local player = self
local actor_claimed_by_self_or_party = actor.claim_id and (actor.claim_id == player.id or party_cache[actor.claim_id])
local action_on_self_or_party = action_targets_self_or_party(act, player)

if actor_claimed_by_self_or_party or action_on_self_or_party then
if debugmode == 1 then
if category == 7 and targets[1] and targets[1].actions and targets[1].actions[1] and res.monster_abilities[targets[1].actions[1].param] then
print('Ready Move:', actor.name, res.monster_abilities[targets[1].actions[1].param].en)
elseif category == 8 and targets[1] and targets[1].actions and targets[1].actions[1] and res.spells[targets[1].actions[1].param] then
print('Begins Casting', actor.name, res.spells[targets[1].actions[1].param].en, res.skills[res.spells[targets[1].actions[1].param].skill].en)
elseif category == 11 and res.monster_abilities[param] then
print('Completed Ready Move:', actor.name, res.monster_abilities[param].en)
elseif category == 4 and res.spells[param] then
print('Completed Casting', actor.name, res.spells[param].en)
end
end

if category == 7 and targets[1] and targets[1].actions and targets[1].actions[1] and targets[1].actions[1].param ~= 0 then
local ability = res.monster_abilities[targets[1].actions[1].param]
if ability then
reaction(actor, category, ability, primarytarget)
end
elseif category == 11 then
local ability = res.monster_abilities[param]
if ability then
reaction(actor, category, ability, primarytarget)
end
elseif category == 8 and targets[1] and targets[1].actions and targets[1].actions[1] and targets[1].actions[1].param ~= 0 then
local ability = res.spells[targets[1].actions[1].param]
if ability then
reaction(actor, category, ability, primarytarget)
end
elseif category == 4 then
local ability = res.spells[param]
if ability then
reaction(actor, category, ability, primarytarget)
end
end
end
end
end)

windower.register_event('prerender', function()

local now = os.clock()
if now < next_prerender then
return
end

next_prerender = now + prerender_interval

-- If disabled, ensure we are not running
if react_enabled == 0 then
if autorun == 1 then
windower.ffxi.run(false)
autorun = 0
end
return
end
if autorun == 1 and autorun_target and autorun_distance and autorun_tofrom then 
local t = windower.ffxi.get_mob_by_index(autorun_target.index)
if t.valid_target and (t.status == 1 or t.status == 0) then 
if autorun_tofrom == 2 then -- run away from
if t.distance:sqrt() > autorun_distance then	
windower.ffxi.run(false)
autorun = 0
else
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
local angle = (math.atan2((t.y - self_vector.y), (t.x - self_vector.x))*180/math.pi)*-1
local run_angle = (angle+180):radian()
if not last_run_angle or math.abs(run_angle - last_run_angle) > movement_angle_threshold then
last_run_angle = run_angle
windower.ffxi.run(run_angle)
end
end
elseif autorun_tofrom == 1 then -- run towards
if t.distance:sqrt() < autorun_distance then	
windower.ffxi.run(false)
autorun = 0
else 
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
local angle = (math.atan2((t.y - self_vector.y), (t.x - self_vector.x))*180/math.pi)*-1
local run_angle = (angle):radian()
if not last_run_angle or math.abs(run_angle - last_run_angle) > movement_angle_threshold then
last_run_angle = run_angle
windower.ffxi.run(run_angle)
end
end
end
else
windower.add_to_chat(chatcolor,"React: Target no longer valid. Stop running.")
windower.ffxi.run(false)
autorun = 0
end 
end
end)

function reaction(actor,category,ability,primarytarget)
local now = os.clock()

local reaction_key = actor.id .. '_' .. ability.en .. '_' .. category

if reaction_cooldowns[reaction_key] and (now - reaction_cooldowns[reaction_key]) < reaction_cooldown_time then
return
end

reaction_cooldowns[reaction_key] = now
if custom_reactions[actor.name] then 
if custom_reactions[actor.name][ability.en] then
if category == 7 or category == 8 then 
if custom_reactions[actor.name][ability.en].ready_reaction then
if custom_reactions[actor.name][ability.en].ready_reaction:lower() == 'turnaround' then 
turnaround(actor)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Turning Around")
end
elseif custom_reactions[actor.name][ability.en].ready_reaction:lower() == 'facemob' then 
facemob(actor)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Facing Mob")
end
elseif string.find(custom_reactions[actor.name][ability.en].ready_reaction:lower(), 'runaway') then 
local actionstring = custom_reactions[actor.name][ability.en].ready_reaction:lower()
local run_distance = string.match(actionstring,"%d+")
runaway(actor,math.floor(run_distance))
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Runaway "..run_distance.." yalms.")
end
elseif string.find(custom_reactions[actor.name][ability.en].ready_reaction:lower(), 'runto') then 
local actionstring = custom_reactions[actor.name][ability.en].ready_reaction:lower()
local run_distance = string.match(actionstring,"%d+")
runto(actor,math.floor(run_distance))
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Runto "..run_distance.." yalms.")
end
else
currentReaction = parseAction(actor,custom_reactions[actor.name][ability.en].ready_reaction)
windower.send_command(currentReaction)
--if chatlog == 1 then 
--windower.add_to_chat(chatcolor,"React Action: "..custom_reactions[actor.name][ability.en].ready_reaction)
--end
end
end
else
if custom_reactions[actor.name][ability.en].complete_reaction then
if custom_reactions[actor.name][ability.en].complete_reaction:lower() == 'turnaround' then 
turnaround(actor)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Turning Around")
end
elseif custom_reactions[actor.name][ability.en].complete_reaction:lower() == 'facemob' then 
facemob(actor)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Facing")
end
elseif string.find(custom_reactions[actor.name][ability.en].complete_reaction:lower(), 'runaway') then 
local actionstring = custom_reactions[actor.name][ability.en].complete_reaction:lower()
local run_distance = string.match(actionstring,"%d+")
runaway(actor,math.floor(run_distance))
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Runaway "..run_distance.." yalms.")
end
elseif string.find(custom_reactions[actor.name][ability.en].complete_reaction:lower(), 'runto') then 
local actionstring = custom_reactions[actor.name][ability.en].complete_reaction:lower()
local run_distance = string.match(actionstring,"%d+")
runto(actor,math.floor(run_distance))
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Runto "..run_distance.." yalms.")
end
elseif custom_reactions[actor.name][ability.en].complete_reaction == '' then
windower.send_command("gs c update")
--if chatlog == 1 then 
--windower.add_to_chat(chatcolor,"React Action: Running gs c update")
--end
else
currentReaction = parseAction(actor, custom_reactions[actor.name][ability.en].complete_reaction)
windower.send_command(currentReaction)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: "..custom_reactions[actor.name][ability.en].complete_reaction)
end
end
end
end
end
end
-- Looking for if the target is yourself, and the magic skill is enhancing or healing magic
if primarytarget and res.skills[ability.skill] then
if (primarytarget.name == self.name and (res.skills[ability.skill].en == "Enhancing Magic" or res.skills[ability.skill].en == "Healing Magic")) then
if debugmode == 1 then
print('Primary Target Self, Spell:',ability.en,'Type:',res.skills[ability.skill].en)
end
if custom_reactions[self.name] then
if custom_reactions[self.name][ability.en] then
if category == 7 or category == 8 then
if custom_reactions[self.name][ability.en].ready_reaction then
currentReaction = parseAction(actor,custom_reactions[self.name][ability.en].ready_reaction)
windower.send_command(currentReaction)
--if chatlog == 1 then 
--windower.add_to_chat(chatcolor,"React Action: "..custom_reactions[self.name][ability.en].ready_reaction)
--end
end
else
if custom_reactions[self.name][ability.en].complete_reaction then
if custom_reactions[self.name][ability.en].complete_reaction == '' then
windower.send_command("gs c update")
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: Running default gs c update")
end
else
currentReaction = parseAction(actor,custom_reactions[self.name][ability.en].complete_reaction)
windower.send_command(currentReaction)
if chatlog == 1 then 
windower.add_to_chat(chatcolor,"React Action: "..custom_reactions[self.name][ability.en].complete_reaction)
end
end
end
end
end
end
end
end
end

windower.register_event('load', function()	
debugmode = 0
chatlog = 1
end)

function turnaround(actor) 
local target = {}
if actor then 
target = actor
else 
target = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().target_index or 0)
end
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
if target then -- Pleaes note if you target yourself you will face due West
local angle = (math.atan2((target.y - self_vector.y), (target.x - self_vector.x))*180/math.pi)*-1
windower.ffxi.turn((angle+180):radian())
else 
windower.add_to_chat(10,"React: You're not targeting anything to turn around from")
end
end

function runaway(actor,action_distance) 
if windower.ffxi.get_player().target_locked then 
windower.send_command("input /lockon")
end
local target = {}
if actor then 
target = actor
else 
target = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().target_index or 0)
end
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
if target and target.name ~= self_vector.name then 
local angle = (math.atan2((target.y - self_vector.y), (target.x - self_vector.x))*180/math.pi)*-1
local run_angle = (angle+180):radian()
if not last_run_angle or math.abs(run_angle - last_run_angle) > movement_angle_threshold then
last_run_angle = run_angle
windower.ffxi.run(run_angle)
end
autorun = 1
autorun_target = target
autorun_distance = action_distance
autorun_tofrom = 2
else 
windower.add_to_chat(10,"React: You're not targeting anything to run away from")
end
end

function facemob(actor)
local target = {}
if actor then
target = actor
else 
target = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().target_index or 0)
end
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
if target then -- Please note if you target yourself you will face Due East
local angle = (math.atan2((target.y - self_vector.y), (target.x - self_vector.x))*180/math.pi)*-1
windower.ffxi.turn((angle):radian())
else
windower.add_to_chat(10,"React: You're not targeting anything to face")
end
end

function runto(actor,action_distance)
local target = {}
if actor then
target = actor
else 
target = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().target_index or 0)
end
local self_vector = windower.ffxi.get_mob_by_index(windower.ffxi.get_player().index or 0)
if target and target.name ~= self_vector.name then -- Please note if you target yourself you will run Due East
local angle = (math.atan2((target.y - self_vector.y), (target.x - self_vector.x))*180/math.pi)*-1
local run_angle = (angle):radian()
if not last_run_angle or math.abs(run_angle - last_run_angle) > movement_angle_threshold then
last_run_angle = run_angle
windower.ffxi.run(run_angle)
end
autorun = 1
autorun_target = target
autorun_distance = action_distance
autorun_tofrom = 1	
else
windower.add_to_chat(10,"React: You're not targeting anything to run to")
end
end

function parseAction(actor,reaction)
local currentAction = string.gsub(reaction, "%$ACTORID", actor.id)
return currentAction
end

-- Help panel
local config = require('config')
local texts = require('texts')
local help_commands = {
{'//react help', 'Open or close this panel.'},
{'//react on', 'Enable reactions.'},
{'//react off', 'Disable reactions and stop automatic movement.'},
{'//react add "actor" "action" ready "reaction"', 'React when the actor starts casting or readies a move.'},
{'//react add "actor" "action" complete "reaction"', 'React when the actor finishes the action.'},
{'//react list "actor"', 'List the reactions saved for this actor.'},
{'//react remove "actor" "action"', 'Remove both reactions for this action.'},
{'//react turnaround', 'Turn away from your target.'},
{'//react facemob', 'Face your target.'},
{'//react runaway [yalms]', 'Run away from your target. Default distance is 18 yalms.'},
{'//react runto [yalms]', 'Approach your target. Default distance is 2 yalms.'},
{'//react stoprun', 'Stop automatic movement.'},
{'//react chatlog', 'Show or hide reaction messages in chat.'},
{'//react debugmode', 'Toggle console output for moves React can detect.'},
{'//react help opacity (0-100)', 'Set the background opacity as a percentage.'},
}

local help_panel
local header_height, row_height, grip_size = 22, 18, 14
local body_top, body_bottom = header_height + 6, 6
local min_height = body_top + row_height + body_bottom
local header_red, header_green, header_blue = 193, 77, 60
local help_positions = {}

-- Help panel fallback
local function load_help_position()
local player = windower.ffxi.get_player()
local name = player and player.name
if not name or not name:match('^[%w_-]+$') then return end
local key = name:lower()
if not help_positions[key] then
help_positions[key] = config.load('data/react-help-position-' .. key .. '.xml', {x = -1, y = -1, width = 700, height = 320, help_opacity = 50})
end
return help_positions[key]
end

local function clamp(value, upper)
return math.max(0, math.min(upper, value))
end


local function close_help()
if not help_panel then return end
for _, entry in ipairs(help_panel.labels) do
entry.label:destroy()
end
for name in pairs(help_panel.rectangles) do windower.prim.delete(name) end
help_panel = nil
end

local function help_rectangle(panel, key, x, y, width, height, red, green, blue)
local name = 'React.Help.' .. key
panel.rectangles[name] = {x = x - panel.x, y = y - panel.y}
windower.prim.create(name)
windower.prim.set_color(name, 255, red, green, blue)
windower.prim.set_position(name, x, y)
windower.prim.set_size(name, width, height)
windower.prim.set_visibility(name, true)
return name
end

local function apply_help_opacity(panel)
local opacity = tonumber(panel.position.help_opacity) or 50
local alpha = math.floor(math.max(0, math.min(100, opacity)) * 255 / 100 + 0.5)
if panel.background then windower.prim.set_color(panel.background, alpha, 24, 24, 24) end
end

local function help_label(panel, value, x, y, size, regular)
local label = texts.new(value, {
bg = {visible = false},
flags = {draggable = false, bold = not regular},
pos = {x = x, y = y},
text = {font = 'Arial', size = size, alpha = 255, red = 255, green = 255, blue = 255,
stroke = {alpha = 255, red = 0, green = 0, blue = 0, width = 0}},
})
panel.labels[#panel.labels + 1] = {label = label, x = x - panel.x, y = y - panel.y}
label:show()
return label
end

local function scroll_help(panel, offset)
panel.offset = math.max(0, math.min(panel.max_offset, offset))
for index, labels in ipairs(panel.rows) do
local line = panel.lines[panel.offset + index]
labels.command:text(line and line.command or '')
labels.description:text(line and line.description or '')
end
if not panel.thumb then return end
panel.thumb_y = panel.track_y + math.floor(
(panel.track_height - panel.thumb_height) * panel.offset / panel.max_offset + 0.5)
windower.prim.set_position(panel.thumb, panel.track_x, panel.thumb_y)
panel.rectangles[panel.thumb].y = panel.thumb_y - panel.y
end

local function move_help(panel, x, y)
x, y = clamp(x, panel.max_x), clamp(y, panel.max_y)
local dx, dy = x - panel.x, y - panel.y
if dx == 0 and dy == 0 then return end
panel.x, panel.y = x, y
panel.track_x, panel.track_y = panel.track_x + dx, panel.track_y + dy
panel.close_x = panel.close_x + dx
if panel.thumb_y then panel.thumb_y = panel.thumb_y + dy end
for name, point in pairs(panel.rectangles) do
windower.prim.set_position(name, x + point.x, y + point.y)
end
for _, entry in ipairs(panel.labels) do
entry.label:pos(x + entry.x, y + entry.y)
end
panel.moved = true
end

local function finish_help_press(panel)
local resize = panel.resize
panel.resize = nil
if resize and (panel.width ~= resize.start_width or panel.height ~= resize.start_height) then
panel.position.width, panel.position.height = panel.width, panel.height
panel.position:save()
end
panel.pressed, panel.drag_offset, panel.header_drag = nil, nil, nil
if panel.moved then
panel.moved = nil
panel.position.x, panel.position.y = panel.x, panel.y
panel.position:save()
end
end

local function wrap_help_column(value, limit)
local lines, line = {}, ''
for word in value:gmatch('%S+') do
if line ~= '' and #line + 1 + #word > limit then
lines[#lines + 1], line = line, ''
end
while #word > limit do
lines[#lines + 1] = word:sub(1, limit)
word = word:sub(limit + 1)
end
line = line == '' and word or line .. ' ' .. word
end
lines[#lines + 1] = line
return lines
end

local function draw_help(commands, position, x, y, width, expanded_height, collapsed, offset)
close_help()
local screen = windower.get_windower_settings()
local screen_width = screen.ui_x_res or screen.x_res or 800
local screen_height = screen.ui_y_res or screen.y_res or 600
width = math.min(width, screen_width)
expanded_height = math.min(expanded_height, screen_height)
local height = collapsed and header_height or expanded_height
local max_x, max_y = math.max(0, screen_width - width), math.max(0, screen_height - height)
x = clamp(x >= 0 and x or math.floor(max_x / 2), max_x)
y = clamp(y >= 0 and y or math.floor(max_y / 4) + 40, max_y)
local divider = math.min(300, math.floor(width * 0.44))
local row_count = math.max(1, math.floor((expanded_height - body_top - body_bottom) / row_height))
local panel = {
x = x, y = y, width = width, height = height, max_x = max_x, max_y = max_y, position = position,
screen_width = screen_width, screen_height = screen_height,
expanded_height = expanded_height, collapsed = collapsed, commands = commands, offset = offset,
labels = {}, rectangles = {}, rows = {}, lines = {},
track_x = x + width - 12, track_y = y + body_top,
track_width = 8, track_height = math.min(row_count * row_height, height - body_top - 11),
close_x = x + width - 22,
}

if not collapsed then
panel.background = help_rectangle(panel, 'background', x, y, width, height, 24, 24, 24)
apply_help_opacity(panel)
end
-- Help panel collapse
help_rectangle(panel, 'header', x, y, width, header_height, header_red, header_green, header_blue)
local icon_y = y + math.floor((header_height - 1) / 2)
local collapse_center_x = x + (collapsed and 10 or 9)
local collapse_radius = 4
local collapse_size = 2 * collapse_radius + 1
help_rectangle(panel, 'collapse.horizontal', collapse_center_x - collapse_radius, icon_y,
collapse_size, 1, 255, 255, 255)
if collapsed then
help_rectangle(panel, 'collapse.vertical', collapse_center_x, icon_y - collapse_radius,
1, collapse_size, 255, 255, 255)
end
help_label(panel, 'React Commands', x + 22, y + 2, 10)
local close_size = 14
local close_glyph_width = 12
local close_label_x = math.floor(panel.track_x + (panel.track_width - close_glyph_width) / 2 + 0.5)
-- Help panel close
local close_label = help_label(panel, 'x', close_label_x, y - 2, close_size, true)
close_label:stroke_color(255, 255, 255)
close_label:stroke_width(0)
help_panel = panel
if collapsed then return end

local command_limit = math.max(1, math.floor((divider - 16) / 9))
local description_limit = math.max(1, math.floor((width - divider - 24) / 9))
for _, entry in ipairs(commands) do
local commands = wrap_help_column(entry[1], command_limit)
local descriptions = wrap_help_column(entry[2], description_limit)
for index = 1, math.max(#commands, #descriptions) do
panel.lines[#panel.lines + 1] = {
command = commands[index] or '',
description = descriptions[index] or '',
}
end
end
panel.max_offset = math.max(0, #panel.lines - row_count)

local visible_rows = math.min(#panel.lines, row_count)
local divider_height = math.min(panel.track_height, visible_rows * row_height)
help_rectangle(panel, 'divider', x + divider, panel.track_y, 1, divider_height, 92, 88, 85)
if panel.max_offset > 0 then
panel.thumb_height = math.min(panel.track_height - 1,
math.max(12, math.floor(panel.track_height * row_count / #panel.lines)))
help_rectangle(panel, 'track', panel.track_x, panel.track_y, panel.track_width,
panel.track_height, math.floor(header_red * 0.3), math.floor(header_green * 0.3), math.floor(header_blue * 0.3))
panel.thumb = help_rectangle(panel, 'thumb', panel.track_x, panel.track_y,
panel.track_width, panel.thumb_height, header_red, header_green, header_blue)
end
local square_size, square_spacing = 3, 5
local grid_width = square_size + square_spacing
local grip_x = panel.track_x + (panel.track_width - grid_width) / 2
local grip_y = y + height - grid_width - 2
for row = 0, 1 do
for column = 0, 1 do
help_rectangle(panel, 'grip.square.' .. row .. '.' .. column,
grip_x + column * square_spacing, grip_y + row * square_spacing,
square_size, square_size, header_red, header_green, header_blue)
end
end
for index = 1, row_count do
local row_y = panel.track_y + (index - 1) * row_height
panel.rows[index] = {
command = help_label(panel, '', x + 8, row_y, 10),
description = help_label(panel, '', x + divider + 8, row_y, 10),
}
end
scroll_help(panel, offset)
end

-- Help Panel fallback
local function toggle_help()
if help_panel then
close_help()
return
end
local position = load_help_position()
if not position then return end
draw_help(help_commands, position, tonumber(position.x) or -1, tonumber(position.y) or -1,
math.max(320, tonumber(position.width) or 640), math.max(min_height, tonumber(position.height) or 300),
false, 0)
end

local function resize_help(panel, x, y, finishing)
local resize = panel.resize
local width = math.min(panel.screen_width - panel.x, math.max(320, x - panel.x + resize.dx))
local height = math.min(panel.screen_height - panel.y, math.max(min_height, y - panel.y + resize.dy))
if width == panel.width and height == panel.height then return panel end
local now = os.clock()
-- Reflow the help rows at most 30 times per second while dragging.
if not finishing and now < resize.next_draw then return panel end
resize.next_draw = now + 1 / 30
draw_help(panel.commands, panel.position, panel.x, panel.y, width, height, false, panel.offset)
help_panel.resize, help_panel.pressed = resize, panel.pressed
return help_panel
end

local function handle_help_mouse(event, x, y, delta)
local panel = help_panel
if not panel then return end

local inside = x >= panel.x and x < panel.x + panel.width
and y >= panel.y and y < panel.y + panel.height
local over_header = inside and y < panel.y + header_height
local over_close = over_header and x >= panel.close_x
local over_collapse = over_header and x < panel.x + 20
local grip_left = panel.track_x + (panel.track_width - grip_size) / 2
local over_grip = inside and not panel.collapsed and x >= grip_left and x < grip_left + grip_size
and y >= panel.y + panel.height - 11

if event == 0 and panel.resize then
resize_help(panel, x, y, false)
return true
elseif event == 0 and panel.header_drag then
move_help(panel, x - panel.header_drag.x, y - panel.header_drag.y)
return true
elseif event == 0 and panel.drag_offset then
local travel = panel.track_height - panel.thumb_height
local position = (y - panel.track_y - panel.drag_offset) / travel
scroll_help(panel, math.floor(position * panel.max_offset + 0.5))
return true
elseif event == 2 and panel.pressed then
if panel.resize then
finish_help_press(resize_help(panel, x, y, true))
return true
end
local collapse = panel.pressed == 'collapse' and over_collapse
local close = panel.pressed == 'close' and over_close
finish_help_press(panel)
if close then
close_help()
elseif collapse then
draw_help(panel.commands, panel.position, panel.x, panel.y, panel.width, panel.expanded_height,
not panel.collapsed, panel.offset)
end
return true
elseif event == 10 and inside then
if not panel.collapsed and delta ~= 0 then
scroll_help(panel, panel.offset + (delta > 0 and -3 or 3))
end
return true
elseif event == 1 and inside then
panel.pressed = 'panel'
if over_close then
panel.pressed = 'close'
elseif over_collapse then
panel.pressed = 'collapse'
elseif over_grip then
panel.resize = {
dx = panel.x + panel.width - x, dy = panel.y + panel.height - y,
start_width = panel.width, start_height = panel.height, next_draw = 0,
}
elseif over_header then
panel.header_drag = {x = x - panel.x, y = y - panel.y}
elseif panel.thumb and x >= panel.track_x and x < panel.track_x + panel.track_width
and y >= panel.track_y and y < panel.track_y + panel.track_height then
if y >= panel.thumb_y and y < panel.thumb_y + panel.thumb_height then
panel.drag_offset = y - panel.thumb_y
else
local page = #panel.rows
scroll_help(panel, panel.offset + (y < panel.thumb_y and -page or page))
end
end
return true
end
end

windower.register_event('mouse', function(event, x, y, delta, blocked)
if blocked then
if help_panel and event == 2 then finish_help_press(help_panel) end
return
end
return handle_help_mouse(event, x, y, delta)
end)

windower.register_event('logout', close_help)
windower.register_event('unload', close_help)

--------------------------------------------------------------------------------
-- Commands
--------------------------------------------------------------------------------

windower.register_event('addon command', function(command, ...)
local args = L{...}
local cmd = (command and command:lower()) or ''
if cmd == 'on' then
react_enabled = 1

-- Performance optimizations
local next_prerender = 0
local prerender_interval = 0.10

local last_run_angle = nil
local movement_angle_threshold = 0.05

local party_cache = {}
local next_party_cache = 0
local party_cache_interval = 2.0

local reaction_cooldowns = {}
local reaction_cooldown_time = 0.5

local valid_categories = S{4,7,8,11}
windower.add_to_chat(chatcolor, "React: Enabled")
return
end

if cmd == 'off' then
react_enabled = 0
if autorun == 1 then
windower.ffxi.run(false)
autorun = 0
end
windower.add_to_chat(chatcolor, "React: Disabled")
return
end

if command:lower() == 'add' then
addaction(args)
end

if command:lower() == 'list' then
listaction(args)
end

if command:lower() == 'chatlog' then
if chatlog == 0 then
chatlog = 1
windower.add_to_chat(chatcolor,"React: Chat log messages On")
else 
chatlog = 0
windower.add_to_chat(chatcolor,"React: Chat log messages Off")
end
end

if command:lower() == 'remove' then
removeaction(args)
end

if command:lower() == 'turnaround' then
turnaround()
end

if command:lower() == 'facemob' then
facemob()
end

if command:lower() == 'runaway' then 
local rundistance = args[1] or 18
runaway(nil,math.floor(rundistance))		
end

if command:lower() == 'runto'  then 
local rundistance = args[1] or 2
runto(nil,math.floor(rundistance))
end

if command:lower() == 'stoprun' then 
windower.ffxi.run(false)
autorun = 0
end

if command:lower() == 'debugmode' then
if debugmode == 0 then
debugmode = 1
windower.add_to_chat(chatcolor,"React: Debug Mode On")
else 
debugmode = 0
windower.add_to_chat(chatcolor,"React: Debug Mode Off")
end
end

if cmd == 'help' then
if #args == 0 then
toggle_help()
return
end
local opacity = tonumber(args[2])
if #args ~= 2 or args[1]:lower() ~= 'opacity' or not opacity
or opacity < 0 or opacity > 100 or opacity ~= math.floor(opacity) then
windower.add_to_chat(chatcolor, 'Usage: //react help opacity (0-100)')
return
end
local position = load_help_position()
if not position then return end
position.help_opacity = opacity
position:save()
if help_panel then apply_help_opacity(help_panel) end
windower.add_to_chat(chatcolor, ('[React] Help background opacity: %d%%'):format(opacity))
end
end)

--------------------------------------------------------------------------------
-- Job change
--------------------------------------------------------------------------------

windower.register_event('job change', function()
windower.send_command('lua r react')    
end)