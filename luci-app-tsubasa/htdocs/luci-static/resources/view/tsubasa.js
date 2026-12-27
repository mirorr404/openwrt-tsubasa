'use strict';
'require view';
'require form';
'require fs';
'require ui';

function ctl(args) {
	return fs.exec('/usr/libexec/tsubasa-ctl', args).then(function(res) {
		return (res.stdout || '') + (res.stderr || '');
	});
}

function notify(text) {
	ui.addNotification(null, E('p', text), 'info');
}

return view.extend({
	load: function() {
		return ctl(['status']).catch(function() { return ''; });
	},

	render: function(statusText) {
		var m, s, o;
		var st = {};
		(statusText || '').split('\n').forEach(function(line) {
			var i = line.indexOf('=');
			if (i > 0) st[line.substring(0, i)] = line.substring(i + 1);
		});

		m = new form.Map('tsubasa', _('Tsubasa'),
			_('专为烂线路做的 UDP 隧道 / VPN：用前向纠错重建丢的包、多路由并行，适合普通线路 VPS 晚高峰丢包时看 YouTube。' +
			  '客户端默认用 yamabiko 引擎（TCP 流模式 + 国内直连分流 + 局域网网关），服务端需开 -streams；也可切换回 tsubasa-tun 逐包模式。'));

		s = m.section(form.TypedSection, 'tsubasa', _('状态'));
		s.anonymous = true;

		o = s.option(form.DummyValue, '_status', _('运行状态'));
		o.rawhtml = true;
		o.cfgvalue = function() {
			var running = st.running === '1';
			var html = running
				? '<span style="color:green"><strong>运行中</strong></span> (PID ' + (st.pid || '?') + ')'
				: '<span style="color:red"><strong>未运行</strong></span>';
			html += '<br/>引擎：' + (st.engine || 'yamabiko');
			html += '<br/>核心：' + (st.version || 'not installed');
			html += '<br/>yamabiko：' + (st.yamabiko_version || 'not installed');
			html += '<br/>TUN：' + (st.tun || 'tsub0') + (st.tun_up === '1' ? ' 已启动 ' + (st.addr || '') : ' 未启动');
			if (st.rx_bytes) html += '<br/>流量：↓ ' + st.rx_bytes + ' B / ↑ ' + st.tx_bytes + ' B';
			return html;
		};

		o = s.option(form.Button, '_restart', _('重启服务'));
		o.inputtitle = _('重启');
		o.onclick = function() {
			return ctl(['restart']).then(function() {
				notify(_('Tsubasa 已重启，稍等几秒刷新状态。'));
			});
		};

		o = s.option(form.Button, '_update_core', _('下载 / 更新核心'));
		o.inputtitle = _('更新核心');
		o.description = _('从 GitHub Releases 下载适用于本机架构（x86_64 / aarch64）的 tsubasa-tun 并校验 SHA256。已装 tsubasa 软件包时不需要。');
		o.onclick = function() {
			notify(_('正在下载核心，可能需要一会儿……'));
			return ctl(['update-core']).then(function(out) {
				ui.showModal(_('更新核心'), [ E('pre', out || _('完成')) ]);
			});
		};

		o = s.option(form.Button, '_update_yamabiko', _('下载 / 更新 yamabiko'));
		o.inputtitle = _('更新 yamabiko');
		o.description = _('从 GitHub Releases 下载适用于本机架构（x86_64 / aarch64）的 yamabiko 并校验 SHA256。已装 yamabiko 软件包时不需要。');
		o.onclick = function() {
			notify(_('正在下载 yamabiko，可能需要一会儿……'));
			return ctl(['update-yamabiko']).then(function(out) {
				ui.showModal(_('更新 yamabiko'), [ E('pre', out || _('完成')) ]);
			});
		};

		o = s.option(form.Button, '_log', _('查看日志'));
		o.inputtitle = _('日志');
		o.onclick = function() {
			return ctl(['log']).then(function(out) {
				ui.showModal(_('Tsubasa 日志'), [
					E('pre', { 'style': 'max-height:60vh;overflow:auto;white-space:pre-wrap' },
						out || _('暂无日志'))
				]);
			});
		};

		s = m.section(form.NamedSection, 'main', 'tsubasa', _('设置'));
		s.addremove = false;

		o = s.option(form.Flag, 'enabled', _('启用'));
		o.rmempty = false;

		o = s.option(form.ListValue, 'mode', _('模式'));
		o.value('client', _('客户端（路由器 → VPS）'));
		o.value('server', _('服务端（落地 / 网关）'));
		o.default = 'client';

		o = s.option(form.ListValue, 'engine', _('客户端引擎'));
		o.value('yamabiko', _('yamabiko（TCP 流模式 + 分流，推荐）'));
		o.value('tsubasa', _('tsubasa-tun（逐包模式）'));
		o.default = 'yamabiko';
		o.description = _('yamabiko 需要服务端开 -streams 才有流模式加速；国内地址自动直连，局域网设备由 yamabiko 网关带入隧道。');
		o.depends('mode', 'client');

		o = s.option(form.ListValue, 'domestic', _('国内直连'));
		o.value('cn', _('中国大陆地址直连'));
		o.value('none', _('不分流，全部走隧道'));
		o.default = 'cn';
		o.depends({ mode: 'client', engine: 'yamabiko' });

		o = s.option(form.Value, 'server', _('服务器地址'));
		o.placeholder = 'vps.example.com:15300';
		o.description = _('VPS 上 tsubasa-tun 服务端的地址:端口。');
		o.depends('mode', 'client');

		o = s.option(form.Value, 'listen', _('监听地址'));
		o.default = ':15300';
		o.description = _('服务端监听的 UDP 端口；可用范围如 :15300-15307 让客户端挑丢包最少的路由。');
		o.depends('mode', 'server');

		o = s.option(form.Value, 'password', _('密码'));
		o.password = true;
		o.description = _('两端必须一致。建议用长随机字符串，不要和其它服务共用。');

		o = s.option(form.Value, 'tun_addr', _('隧道地址'));
		o.default = '10.9.0.2/24';
		o.description = _('客户端常用 10.9.0.2/24，服务端用 10.9.0.1/24。带 IPv6 时写 10.9.0.2/24,fd09::2/64。');

		o = s.option(form.Value, 'routes', _('走隧道的路由'));
		o.default = '0.0.0.0/0';
		o.description = _('0.0.0.0/0 为全局模式。只想走部分网段时填逗号分隔的 CIDR。注意：只填 IPv4 时 IPv6 可能直连泄漏，不用 IPv6 建议在路由器上关闭。');
		o.depends({ mode: 'client', engine: 'tsubasa' });

		o = s.option(form.Value, 'paths', _('并行路由数'));
		o.datatype = 'uinteger';
		o.default = '4';
		o.description = _('客户端同时开几条 socket 路由，丢包线路上 4~8 较合适，太高浪费带宽。');
		o.depends('mode', 'client');

		o = s.option(form.ListValue, 'transport', _('传输方式'));
		o.value('udp', 'UDP');
		o.value('auto', _('自动（UDP 不通时试 fake-TCP）'));
		o.value('faketcp', 'fake-TCP');
		o.default = 'udp';
		o.depends('mode', 'client');

		o = s.option(form.Flag, 'fec', _('前向纠错 (FEC)'));
		o.default = '1';
		o.description = _('两端都要开。这是抗丢包的核心，代价是多用一些带宽。');

		o = s.option(form.Flag, 'obfs', _('混淆 (obfs)'));
		o.default = '1';
		o.depends('mode', 'client');

		o = s.option(form.ListValue, 'look', _('外观伪装'));
		o.value('', _('不用（按 obfs 设置）'));
		o.value('quic', 'QUIC / HTTP3');
		o.depends('mode', 'client');

		o = s.option(form.Value, 'look_name', _('伪装站点名'));
		o.placeholder = 'www.example.org';
		o.description = _('配合 QUIC 伪装：一个支持 HTTP/3 的站点名，服务端最好监听 443。');
		o.depends({ mode: 'client', look: 'quic' });

		o = s.option(form.Flag, 'lan_nat', _('局域网设备走隧道'));
		o.default = '1';
		o.description = _('给 LAN 转发加 NAT，让手机/电脑等局域网设备也走隧道。关掉则只有路由器本身走隧道。');
		o.depends('mode', 'client');

		o = s.option(form.Value, 'lan_iface', _('局域网接口'));
		o.default = 'br-lan';
		o.depends('mode', 'client');

		o = s.option(form.Flag, 'gateway', _('网关模式 (NAT 出网)'));
		o.default = '1';
		o.depends('mode', 'server');

		o = s.option(form.Flag, 'streams', _('TCP 流模式 (-streams)'));
		o.default = '1';
		o.description = _('给 yamabiko 客户端用，丢包时 TCP 明显更快。');
		o.depends('mode', 'server');

		o = s.option(form.Flag, 'multi', _('多客户端'));
		o.default = '1';
		o.depends('mode', 'server');

		o = s.option(form.Flag, 'open_firewall', _('自动放行监听端口'));
		o.default = '1';
		o.depends('mode', 'server');

		o = s.option(form.Value, 'max_rate', _('端口带宽上限'));
		o.placeholder = '100M';
		o.description = _('服务端端口的标称带宽，如 100M / 1G，可留空。');
		o.depends('mode', 'server');

		o = s.option(form.Value, 'core_path', _('核心路径'));
		o.default = '/usr/bin/tsubasa-tun';

		o = s.option(form.Flag, 'verbose', _('详细日志'));
		o.default = '0';

		o = s.option(form.Value, 'extra_args', _('额外参数'));
		o.placeholder = '-keepalive 10s';
		o.description = _('直接附加给 tsubasa-tun 的参数，空格分隔，值里不要带空格。');

		return m.render();
	}
});
