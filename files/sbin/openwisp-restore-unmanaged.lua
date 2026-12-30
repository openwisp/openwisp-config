#!/usr/bin/env lua
-- restores unmanaged configurations
local uci = require('uci')
local lfs = require('lfs')
local utils = require('openwisp.utils')

-- parse arguments
local test = false
local arg = {...}
for key, value in pairs(arg) do
  -- test argument
  if value == '--test=1' then test = true; end
end

local standard_prefix = test and '../tests/' or '/etc/'
local unmanaged_prefix = test and '../tests/' or '/tmp/openwisp/'
local standard_path = standard_prefix .. 'config/'
local unmanaged_path = unmanaged_prefix .. 'unmanaged/'
local uci_tmp_path = '/tmp/openwisp/.uci'

-- standard cursor
local standard = uci.cursor(standard_path)
-- unmanaged cursor
local unmanaged = uci.cursor(unmanaged_path, uci_tmp_path)

local function read_indices(path)
  local indices = {}
  local file = io.open(path, 'r')
  if not file then return indices end
  local line_number = 0
  for line in file:lines() do
    line_number = line_number + 1
    if string.match(line, '%S') then
      local index = tonumber(line)
      if index and index == math.floor(index) and index >= 0 then
        indices[line_number] = index
      else
        print('WARNING: invalid index in ' .. path .. ' at line ' .. line_number)
      end
    end
  end
  file:close()
  return indices
end

local function restore_file(file)
  local sections = {}
  unmanaged:foreach(file, nil, function(section)
    table.insert(sections, section)
  end)
  local indices = read_indices(unmanaged_path .. file .. '.index')
  local restored = {}
  -- Collect all section names to delete first
  local section_names = {}
  for _, section in ipairs(sections) do
    table.insert(section_names, section['.name'])
  end
  -- Delete all old sections first to avoid race condition
  for _, name in ipairs(section_names) do
    standard:delete(file, name)
  end
  -- Restore all sections from backup
  for _, section in ipairs(sections) do
    local name = utils.write_uci_section(standard, file, section, true)
    if name then
      table.insert(restored, {name = name, position = #restored + 1})
    end
  end
  if #restored > 0 then
    local count = 0
    standard:foreach(file, nil, function()
      count = count + 1
    end)
    table.sort(restored, function(a, b)
      return a.position < b.position
    end)
    local previous_target = -1
    for _, item in ipairs(restored) do
      local target = item.index
      if target <= previous_target then target = previous_target + 1 end
      if target > count - 1 then target = count - 1 end
      standard:reorder(file, item.name, target)
      previous_target = target
    end
  end
  standard:commit(file)
end

for file in lfs.dir(unmanaged_path) do
  if file ~= '.' and file ~= '..' and not string.match(file, '%.index$') then restore_file(file) end
end
