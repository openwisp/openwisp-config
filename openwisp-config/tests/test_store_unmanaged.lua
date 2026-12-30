-- manually add lib dir to lua package path
package.path = package.path .. ';../files/lib/?.lua'
require('os')
require('io')
local luaunit = require('luaunit')
local store_unmanaged = assert(loadfile("../files/sbin/openwisp-store-unmanaged.lua"))
local default_blocks = "system.ntp " .. "system.@led " .. "network.loopback " .. "network.@globals " ..
                         "network.lan " .. "network.wan " .. "network.@switch " .. "network.@switch_vlan"
local write_dir = './unmanaged/'
local assertNotNil = luaunit.assertNotNil
local assertNil = luaunit.assertNil
local assertEquals = luaunit.assertEquals

local function _clean()
  os.remove(write_dir .. 'network')
  os.remove(write_dir .. 'network.index')
  os.remove(write_dir .. 'system')
  os.remove(write_dir .. 'system.index')
  os.remove(write_dir)
end

local function read_file(path)
  local file = io.open(path)
  assertNotNil(file)
  local contents = file:read('*all')
  file:close()
  return contents
end

TestStoreUnmanaged = {setUp = _clean, tearDown = _clean}

function TestStoreUnmanaged.test_empty()
  store_unmanaged('--test=1')
  assertNil(io.open(write_dir .. 'network'))
  assertNil(io.open(write_dir .. 'system'))
end

function TestStoreUnmanaged.test_default()
  store_unmanaged('--test=1', '-o=' .. default_blocks)
  -- ensure network config file has been created correctly
  local networkFile = io.open(write_dir .. 'network')
  assertNotNil(networkFile)
  local networkContents = networkFile:read('*all')
  assertNotNil(string.find(networkContents, "config interface 'loopback'"))
  assertNotNil(string.find(networkContents, "option ipaddr '127.0.0.1'"))
  assertNotNil(string.find(networkContents, "option ula_prefix 'fd8e:f40a:6701::/48'"))
  assertNotNil(string.find(networkContents, "config interface 'wan'"))
  assertNotNil(string.find(networkContents, "config switch"))
  assertNotNil(string.find(networkContents, "option vlan '2'"))
  assertNotNil(string.find(networkContents, "option vlan '1'"))
  assertNil(string.find(networkContents, "config interface 'wlan0'"))
  assertNil(string.find(networkContents, "config interface 'wlan1'"))
  -- ensure system config file exists
  local systemFile = io.open(write_dir .. 'system')
  assertNotNil(systemFile)
  local systemContents = systemFile:read('*all')
  assertNotNil(string.find(systemContents, "list server '1.openwrt.pool.ntp.org'"))
  assertNotNil(string.find(systemContents, "config led 'led_usb1'"))
  assertNotNil(string.find(systemContents, "config led 'led_usb2'"))
  assertNotNil(string.find(systemContents, "config led 'led_wlan2g'"))
  assertNil(string.find(systemContents, "option hostname 'OpenWrt'"))
end

function TestStoreUnmanaged.test_specific_name()
  store_unmanaged('--test=1', '-o="system.ntp"')
  local file = io.open(write_dir .. 'system')
  assertNotNil(file)
  local contents = file:read('*all')
  assertNotNil(file)
  assertNil(string.find(contents, "config led 'led_usb1'"))
  assertNil(string.find(contents, "option hostname 'OpenWrt'"))
  assertNotNil(string.find(contents, "list server '1.openwrt.pool.ntp.org'"))
  assertEquals(read_file(write_dir .. 'system.index'), '1\n')
end

function TestStoreUnmanaged.test_specific_type()
  store_unmanaged('--test=1', '-o="system.@led"')
  local file = io.open(write_dir .. 'system')
  assertNotNil(file)
  local contents = file:read('*all')
  assertNotNil(file)
  assertNotNil(string.find(contents, "config led 'led_usb1'"))
  assertNotNil(string.find(contents, "config led 'led_usb2'"))
  assertNotNil(string.find(contents, "config led 'led_wlan2g'"))
  assertNil(string.find(contents, "option hostname 'OpenWrt'"))
  assertNil(string.find(contents, "list server '1.openwrt.pool.ntp.org'"))
  assertEquals(read_file(write_dir .. 'system.index'), '2\n3\n4\n5\n')
end

function TestStoreUnmanaged.test_selector_order_preserves_indices()
  store_unmanaged('--test=1', '-o="network.wan network.loopback"')
  local contents = read_file(write_dir .. 'network')
  local wanPosition = string.find(contents, "config interface 'wan'")
  local loopbackPosition = string.find(contents, "config interface 'loopback'")
  assertNotNil(wanPosition)
  assertNotNil(loopbackPosition)
  luaunit.assertTrue(wanPosition > loopbackPosition)
  assertEquals(read_file(write_dir .. 'network.index'), '2\n0\n')
end

function TestStoreUnmanaged.test_overlapping_selectors_align_indices()
  store_unmanaged('--test=1', '-o="network.lan network.@interface"')
  local contents = read_file(write_dir .. 'network')
  local headers = {}
  for line in string.gmatch(contents, '[^\r\n]+') do
    if string.sub(line, 1, 7) == 'config ' then table.insert(headers, line) end
  end
  assertEquals(headers[1], "config interface 'lan'")
  assertEquals(headers[2], "config interface 'loopback'")
  assertEquals(#headers, 6, 'duplicate named section must be stored once')
  assertEquals(read_file(write_dir .. 'network.index'), '2\n0\n4\n6\n7\n8\n')
end

function TestStoreUnmanaged.test_unrecognized_config_option()
  store_unmanaged('--test=1', '-o="network.vpn"')
  local file = io.open(write_dir .. 'network')
  assertNotNil(file)
  local contents = file:read('*all')
  assertNil(string.find(contents, "vpn"))
end

function TestStoreUnmanaged.test_unrecognized_config_type()
  store_unmanaged('--test=1', '-o="network.@vpn"')
  local file = io.open(write_dir .. 'network')
  assertNotNil(file)
  local contents = file:read('*all')
  assertNil(string.find(contents, "vpn"))
end

function TestStoreUnmanaged.test_unrecognized_config()
  store_unmanaged('--test=1', '-o="totally.@wrong"')
  assertNil(io.open(write_dir .. 'totally'))
  assertNil(io.open(write_dir .. 'totally.index'))
end

function TestStoreUnmanaged.test_duplicate_list()
  store_unmanaged('--test=1', '-o=network.wlan0')
  local file = io.open(write_dir .. 'network')
  assertNotNil(file)
  local contents = file:read('*all')
  assertNotNil(string.find(contents, "list ipaddr '172.27.254.251/16'"))
  -- count occurrences of list setting and ensure is not repeated
  local _, count = string.gsub(contents, "list ipaddr '172.27.254.251/16'", "")
  assertEquals(count, 1)
end

os.exit(luaunit.LuaUnit.run())
