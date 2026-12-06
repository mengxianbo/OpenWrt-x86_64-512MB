module("luci.controller.auth_proxy", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/auth-proxy") then
		return
	end
	entry({"admin", "services", "auth-proxy"}, cbi("auth_proxy"), _("公网认证代理"), 91).dependent = false
end
