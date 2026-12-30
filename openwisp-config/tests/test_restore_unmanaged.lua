-- manually add lib dir to lua package path
package.path = package.path .. ';../files/lib/?.lua'
require('os')
require('io')
local luaunit = require('luaunit')
local restore_unmanaged = assert(loadfile("../files/sbin/openwisp-restore-unmanaged.lua"))
local write_dir = './unmanaged/'

local function write_index(contents)
  local file = io.open(write_dir .. 'network.index', 'w')
  luaunit.assertNotNil(file)
  file:write(contents)
  file:close()
end

local function read_network()
  local file = io.open('./config/network')
  luaunit.assertNotNil(file)
  local contents = file:read('*all')
  file:close()
  return contents
end

local function config_headers(contents)
  local headers = {}
  for line in string.gmatch(contents, '[^\r\n]+') do
    if string.sub(line, 1, 7) == 'config ' then table.insert(headers, line) end
  end
  return headers
end

TestRestoreUnmanaged = {
  setUp = function()
    os.execute('mkdir ' .. write_dir)
    os.execute('cp ./config/network ./restore/network-backup')
    os.execute('cp ./restore/network ' .. write_dir)
  end,
  tearDown = function()
    os.execute('mv ./restore/network-backup ./config/network')
    os.execute('rm -rf ' .. write_dir)
  end
}

function TestRestoreUnmanaged.test_empty()
  restore_unmanaged('--test=1')
  os.execute('rm -rf ' .. write_dir)
  local file = io.open(write_dir .. 'network')
  luaunit.assertNil(file)
end

function TestRestoreUnmanaged.test_default()
  restore_unmanaged('--test=1')
  local file = io.open(write_dir .. 'network')
  luaunit.assertNotNil(file)
  local contents = file:read('*all')
  luaunit.assertNotNil(string.find(contents, "option unmanaged_test '1'"))
  luaunit.assertNotNil(string.find(contents, "option ifname 'eth0'"))
  luaunit.assertNil(string.find(contents, "option test_restore '1'"))
end

function TestRestoreUnmanaged.test_duplicate()
  restore_unmanaged('--test=1')
  restore_unmanaged('--test=1')
  local file = io.open(write_dir .. 'network')
  luaunit.assertNotNil(file)
  local contents = file:read('*all')
  local _, count = string.gsub(contents, "list ipaddr '10.0.0.1/24'", "")
  luaunit.assertEquals(count, 1)
end

function TestRestoreUnmanaged.test_order_is_restored()
  write_index('0\n1\n')
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[1], "config interface 'lan'")
  luaunit.assertEquals(headers[2], "config interface 'wan'")
end

function TestRestoreUnmanaged.test_anonymous_order_is_restored()
  os.execute('cp ./restore/network-anon ' .. write_dir .. 'network')
  write_index('0\n1\n')
  restore_unmanaged('--test=1')
  local contents = read_network()
  local headers = config_headers(contents)
  luaunit.assertEquals(headers[1], "config interface 'lan'")
  luaunit.assertEquals(headers[2], 'config globals')
  local _, count = string.gsub(contents, 'config globals', '')
  luaunit.assertEquals(count, 1)
  luaunit.assertNotNil(string.find(contents, "option ula_prefix 'fd8e:f40a:6701::/48'"))
end

function TestRestoreUnmanaged.test_out_of_range_index_is_clamped()
  write_index('999\n0\n')
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[1], "config interface 'wan'")
  luaunit.assertEquals(headers[#headers], "config interface 'lan'")
end

function TestRestoreUnmanaged.test_relative_order_on_collision()
  write_index('999\n999\n')
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[#headers - 1], "config interface 'lan'")
  luaunit.assertEquals(headers[#headers], "config interface 'wan'")
end

function TestRestoreUnmanaged.test_in_range_collision_preserves_order()
  write_index('0\n0\n')
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[1], "config interface 'lan'")
  luaunit.assertEquals(headers[2], "config interface 'wan'")
end

function TestRestoreUnmanaged.test_invalid_index_falls_back()
  write_index('not-an-index\n')
  restore_unmanaged('--test=1')
  local contents = read_network()
  luaunit.assertNotNil(string.find(contents, "option unmanaged_test '1'"))
  luaunit.assertNotNil(string.find(contents, "option ifname 'eth0'"))
end

function TestRestoreUnmanaged.test_missing_index_appends_sections()
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[#headers - 1], "config interface 'lan'")
  luaunit.assertEquals(headers[#headers], "config interface 'wan'")
end

function TestRestoreUnmanaged.test_invalid_index_warns()
  write_index('0\nnot-an-index\n\n')
  local messages = {}
  local original_print = print
  rawset(_G, 'print', function(message)
    table.insert(messages, message)
  end)
  local ok, err = pcall(restore_unmanaged, '--test=1')
  rawset(_G, 'print', original_print)
  luaunit.assertTrue(ok, err)
  luaunit.assertEquals(#messages, 1)
  luaunit.assertNotNil(string.find(messages[1], 'network.index'))
  luaunit.assertNotNil(string.find(messages[1], 'line 2'))
end

function TestRestoreUnmanaged.test_order_is_idempotent()
  write_index('0\n1\n')
  restore_unmanaged('--test=1')
  restore_unmanaged('--test=1')
  local headers = config_headers(read_network())
  luaunit.assertEquals(headers[1], "config interface 'lan'")
  luaunit.assertEquals(headers[2], "config interface 'wan'")
end

os.exit(luaunit.LuaUnit.run())
