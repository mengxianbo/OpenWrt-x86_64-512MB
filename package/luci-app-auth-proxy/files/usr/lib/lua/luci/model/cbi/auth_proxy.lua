local sys = require "luci.sys"

local m = Map("auth-proxy", translate("公网认证代理"),
	translate("公网 IPv4 与 Cloudflare Tunnel 双入口。所有客户端必须通过独立账号密码认证。请先创建强密码账号；默认关闭服务和公网防火墙入口。"))
m.on_after_commit = function()
	sys.call("/etc/init.d/auth-proxy restart >/dev/null 2>&1")
end

local s = m:section(NamedSection, "main", "auth-proxy", translate("服务与入口"))
s.addremove = false

local enabled = s:option(Flag, "enabled", translate("启用代理服务"))
enabled.default = "0"
enabled.rmempty = false

local public = s:option(Flag, "public_enabled", translate("允许公网 IPv4 直连"))
public.default = "0"
public.rmempty = false
public.description = translate("启用后自动添加 WAN TCP 防火墙规则；请确认 WAN 侧有公网 IPv4，且上游光猫/爱快已转发端口。")

local http = s:option(Flag, "http_enabled", translate("启用 HTTP 代理"))
http.default = "1"
http.rmempty = false

local hp = s:option(Value, "http_port", translate("HTTP 端口"))
hp.datatype = "port"
hp.default = "3128"
hp.rmempty = false

local socks = s:option(Flag, "socks_enabled", translate("启用 SOCKS5 代理"))
socks.default = "1"
socks.rmempty = false

local sp = s:option(Value, "socks_port", translate("SOCKS5 端口"))
sp.datatype = "port"
sp.default = "1080"
sp.rmempty = false

local max = s:option(Value, "maxconn", translate("最大并发连接数"))
max.datatype = "range(1,4096)"
max.default = "128"
max.rmempty = false

local cf = m:section(NamedSection, "main", "auth-proxy", translate("Cloudflare Tunnel"))
cf.addremove = false

local cfe = cf:option(Flag, "cloudflare_enabled", translate("启用 Cloudflare Tunnel"))
cfe.default = "0"
cfe.rmempty = false

local token = cf:option(Value, "cloudflare_token", translate("Tunnel Token"))
token.password = true
token.rmempty = true
token.description = translate("填写 Cloudflare Zero Trust 中远程托管 Tunnel 的 Token。请在 Cloudflare 控制台分别把两个 Public Hostname 的服务指向 tcp://localhost:3128 与 tcp://localhost:1080。")

local note = cf:option(DummyValue, "_client_note", translate("客户端连接方式"))
note.rawhtml = false
function note.cfgvalue()
	return "客户端需安装 cloudflared，并执行 cloudflared access tcp --hostname 代理域名 --url 127.0.0.1:本地端口；然后把本地端口填入 HTTP 或 SOCKS5 客户端。Cloudflare Access 策略与本插件账号密码是两层独立认证。"
end

local users = m:section(TypedSection, "user", translate("代理账号管理"))
users.addremove = true
users.anonymous = false
users.sortable = true
users.template = "cbi/tblsection"

local ue = users:option(Flag, "enabled", translate("启用"))
ue.default = "1"
ue.rmempty = false

local un = users:option(Value, "username", translate("用户名"))
un.rmempty = false
un.datatype = "uciname"
un.description = translate("仅允许字母、数字、点、下划线和短横线。")

local pw = users:option(Value, "password", translate("密码"))
pw.password = true
pw.rmempty = false
pw.description = translate("至少 12 位；仅允许字母、数字及 _ ! @ # % + = . , - 字符。")

local status = m:section(SimpleSection, translate("状态与安全"))
local st = status:option(DummyValue, "_service_status", translate("当前状态"))
st.rawhtml = false
function st.cfgvalue()
	local pid = sys.exec("pidof 3proxy 2>/dev/null")
	if pid and pid ~= "" then
		return translate("3proxy 运行中，进程：") .. pid:gsub("%s+$", "")
	end
	return translate("未运行（服务默认关闭；保存配置后生效）")
end

local log = status:option(DummyValue, "_log_command", translate("日志"))
log.rawhtml = false
function log.cfgvalue()
	return "logread -e auth-proxy；访问日志：/var/log/auth-proxy/access.log"
end

return m
