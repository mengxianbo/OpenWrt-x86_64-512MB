local sys = require "luci.sys"

local m = Map("auth-proxy", translate("公网认证代理"),
	translate("公网 IPv4 与 Cloudflare Tunnel 双入口。所有客户端必须通过独立账号密码认证。服务默认关闭，公网直连强制要求 TLS 证书。"))
m.on_after_commit = function()
	sys.call("chmod 600 /etc/config/auth-proxy")
	sys.call("/etc/init.d/auth-proxy restart >/dev/null 2>&1")
end

local s = m:section(NamedSection, "main", "auth-proxy", translate("服务与公网 IPv4 入口"))
s.addremove = false

local enabled = s:option(Flag, "enabled", translate("启用代理服务"))
enabled.default = "0"
enabled.rmempty = false

local public = s:option(Flag, "public_enabled", translate("启用公网 IPv4 直连"))
public.default = "0"
public.rmempty = false
public.description = translate("公网入口只接受 TLS 加密连接。启用后自动添加 WAN TCP 防火墙规则；若 OpenWrt 位于爱快后方，还需在爱快上转发端口。")

local http = s:option(Flag, "http_enabled", translate("启用 HTTP 代理"))
http.default = "1"
http.rmempty = false

local hp = s:option(Value, "http_port", translate("HTTP / HTTPS 代理端口"))
hp.datatype = "port"
hp.default = "3128"
hp.rmempty = false
hp.description = translate("公网直连时这是 HTTPS 代理端口；Cloudflare Tunnel 内部固定使用 127.0.0.1:13128。")

local socks = s:option(Flag, "socks_enabled", translate("启用 SOCKS5 代理"))
socks.default = "1"
socks.rmempty = false

local sp = s:option(Value, "socks_port", translate("SOCKS5 代理端口"))
sp.datatype = "port"
sp.default = "1080"
sp.rmempty = false
sp.description = translate("公网直连使用 TLS 包装的 SOCKS5，客户端必须支持 SOCKS5-over-TLS；Cloudflare Tunnel 内部固定使用 127.0.0.1:11080。")

local cert = s:option(Value, "tls_cert", translate("公网 TLS 证书路径"))
cert.default = "/etc/ssl/auth-proxy/server.crt"
cert.rmempty = false

local key = s:option(Value, "tls_key", translate("公网 TLS 私钥路径"))
key.default = "/etc/ssl/auth-proxy/server.key"
key.rmempty = false
key.description = translate("证书需匹配你的代理域名，并包含 SAN；请将私钥文件权限设为 600。未配置有效证书时，公网入口不会开放。")

local max = s:option(Value, "maxconn", translate("最大并发连接数"))
max.datatype = "range(1,4096)"
max.default = "128"
max.rmempty = false

local cf = m:section(NamedSection, "main", "auth-proxy", translate("Cloudflare Tunnel 入口"))
cf.addremove = false

local cfe = cf:option(Flag, "cloudflare_enabled", translate("启用 Cloudflare Tunnel"))
cfe.default = "0"
cfe.rmempty = false

local token = cf:option(Value, "cloudflare_token", translate("Tunnel Token"))
token.password = true
token.rmempty = true
token.description = translate("填写 Cloudflare Zero Trust 中远程托管 Tunnel 的 Token。Cloudflare 控制台需建立两个 TCP Public Hostname：HTTP 指向 tcp://127.0.0.1:13128，SOCKS5 指向 tcp://127.0.0.1:11080。")

local note = cf:option(DummyValue, "_client_note", translate("客户端连接方式"))
note.rawhtml = false
function note.cfgvalue()
	return "客户端安装 cloudflared 后执行：cloudflared access tcp --hostname 代理域名 --url 127.0.0.1:本地端口。HTTP 代理客户端连接本地端口；SOCKS5 客户端连接本地端口。Cloudflare Access 策略与本插件账号密码是两层独立认证。"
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
function un.validate(self, value)
	if value and #value >= 1 and #value <= 64 and value:match("^[A-Za-z0-9_.-]+$") then
		return value
	end
	return nil, translate("用户名仅允许 1-64 位字母、数字、点、下划线和短横线。")
end

local pw = users:option(Value, "password", translate("密码"))
pw.password = true
pw.rmempty = false
function pw.validate(self, value)
	if value and #value >= 12 and #value <= 128 and value:match("^[A-Za-z0-9_!@#%%+=.,-]+$") then
		return value
	end
	return nil, translate("密码必须为 12-128 位，仅允许字母、数字及 _ ! @ # % + = . , - 字符。")
end

local status = m:section(SimpleSection, translate("状态与安全"))
local st = status:option(DummyValue, "_service_status", translate("当前状态"))
st.rawhtml = false
function st.cfgvalue()
	local pid = sys.exec("pidof 3proxy 2>/dev/null")
	if pid and pid ~= "" then
		return translate("3proxy 运行中，进程：") .. pid:gsub("%s+$", "")
	end
	return translate("未运行（服务默认关闭；至少添加一个有效账号后启用）")
end

local log = status:option(DummyValue, "_log_command", translate("日志"))
log.rawhtml = false
function log.cfgvalue()
	return "logread -e auth-proxy；访问日志：/var/log/auth-proxy/public.log 与 tunnel.log"
end

return m
