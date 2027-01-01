// SPDX-License-Identifier: GPL-2.0-only
// Use the upstream M1/M2 fixtures, but exercise the production UCI write path.
#define main upstream_suite_main
#include "tests/test_zwrt_fttr.c"
#undef main
#define ZWRT_WIFI_CMD "/bin/true"
#include "src/backends/backend_zwrt.c"

static struct zmesh_agent_ctx ag;
static uint8_t ctrl[6] = { 2, 3, 4, 5, 6, 7 };

static zmesh_err_t deliver(const char *ssid)
{
	struct zmesh_wsc_session reg = {0};
	struct zmesh_intent_ir in = { .akm_mask = ZMESH_AKM_PSK2 };
	uint8_t cmdu[1536], reply[1536];
	size_t len, rep_len;

	strcpy(in.ssid, ssid);
	strcpy(in.passphrase, "test-1234");
	start_wsc(&ag, ctrl, &reg);
	assert(zmesh_wsc_build_m2_cmdu(&reg, ctrl, &in, 31U, NULL,
				       cmdu, sizeof(cmdu), &len) == ZMESH_OK);
	return zmesh_agent_handle_cmdu(&ag, ctrl, cmdu, len, reply, sizeof(reply), &rep_len);
}

static zmesh_err_t toggle_ft(bool enable)
{
	struct zmesh_ext_ft_config_msg ft = { .enable = enable, .mdid = 0x1234 };
	struct zmesh_cmdu_writer writer;
	uint8_t cmdu[256], reply[256];
	size_t len, rep_len;

	zmesh_cmdu_init(&writer, cmdu, sizeof(cmdu), ZMESH_CMDU_VENDOR_SPECIFIC, 32U,
			ZMESH_1905_FLAG_LAST_FRAG);
	assert(zmesh_ext_put_ft_config(&writer, &ft, 0U) == ZMESH_OK);
	assert(zmesh_cmdu_finish(&writer, &len) == ZMESH_OK);
	return zmesh_agent_handle_cmdu(&ag, ctrl, cmdu, len, reply, sizeof(reply), &rep_len);
}

int main(void)
{
	mkdir_p("etc/config");
	mkdir_p("work");
	write_text("etc/config/wireless",
		   "config wifi-device 'radio0'\n option band '2g'\n"
		"config wifi-device 'radio1'\n option band '5g'\n option disabled '1'\n"
		"config wifi-device 'radio2'\n option band '6g'\n option disabled '1'\n option zmesh_orig_disabled '0'\n option zmesh_set_disabled '1'\n"
		   "config wifi-iface 'default_radio0'\n option device 'radio0'\n option mode 'ap'\n option network 'lan'\n"
		"config wifi-iface 'default_radio1'\n option device 'radio1'\n option mode 'ap'\n option network 'lan'\n"
		"config wifi-iface 'default_radio2'\n option device 'radio0'\n option mode 'ap'\n option network 'lan'\n option disabled '1'\n"
		   "config wifi-iface 'iot'\n option device 'radio0'\n option mode 'ap'\n list network 'lan'\n"
		"config wifi-iface 'guest'\n option device 'radio0'\n option mode 'ap'\n list network 'guest'\n"
		"config wifi-iface 'mixed'\n option device 'radio0'\n option mode 'ap'\n list network 'lan'\n list network 'guest'\n"
		"config wifi-iface 'extra'\n option device 'radio0'\n option mode 'ap'\n option network 'lan'\n"
		"config wifi-iface 'unknown'\n option device 'radio0'\n option mode 'ap'\n"
		"config wifi-iface 'orphan'\n option mode 'ap'\n option network 'lan'\n"
		"config wifi-iface 'managed'\n option device 'radio2'\n option mode 'ap'\n option network 'lan'\n"
		"config wifi-iface\n option device 'radio0'\n option mode 'ap'\n option network 'lan'\n");
	zmesh_zwrt_set_root_prefix(".");
	g_root_commands = true;
	zmesh_zwrt_set_work_dir("work");
	zmesh_zwrt_set_options(false, 2U, "br-lan");
	zmesh_agent_init(&ag, "br-lan", "work");
	zmesh_agent_register_builtins(&ag);
	assert(zmesh_agent_select_backend(&ag, "zwrt") == ZMESH_OK);
	ag.wired_pairing = true;
	unsetenv("ZMESH_MANAGED_IFACES");
	assert(zmesh_fttr_open_pair_window("", "work", 120U));

	setenv("FAIL_COMMIT", "1", 1);
	assert(deliver("failed") == ZMESH_ERR_IO);
	assert(!ag.configured && !ag.current_intent.ssid[0] && !ag.pending_2pc_armed);
	assert(zmesh_mac_is_zero(ag.wired_controller) && access(WIRED_CONTROLLER_FILE, F_OK) != 0);
	assert(zmesh_fttr_pair_window_active("", "work", NULL));
	unsetenv("FAIL_COMMIT");
	assert(deliver("before") == ZMESH_OK);
	assert(ag.configured && ag.intents_applied == 1 && !ag.config_due);
	assert(!memcmp(ag.wired_controller, ctrl, 6));
	assert(!zmesh_fttr_pair_window_active("", "work", NULL));

	setenv("FAIL_COMMIT", "1", 1);
	assert(deliver("after") == ZMESH_ERR_IO);
	assert(ag.config_due && !ag.pending_2pc_armed && ag.intents_applied == 1);
	assert(!strcmp(ag.current_intent.ssid, "before"));
	assert(file_contains("uci.log", "revert wireless"));
	unsetenv("FAIL_COMMIT");
	setenv("ZMESH_MANAGED_IFACES", "guest mixed unknown orphan extra_suffix", 1);
	assert(deliver("none") == ZMESH_ERR_NOENT);
	assert(!strcmp(ag.current_intent.ssid, "before"));
	setenv("ZMESH_MANAGED_IFACES", "iot guest mixed", 1);
	assert(deliver("custom") == ZMESH_OK);
	assert(!strcmp(ag.current_intent.ssid, "custom"));
	bool ft = ag.current_intent.roam_11r;
	setenv("FAIL_COMMIT", "1", 1);
	assert(toggle_ft(!ft) == ZMESH_ERR_IO);
	assert(ag.current_intent.roam_11r == ft);
	unsetenv("FAIL_COMMIT");
	assert(toggle_ft(!ft) == ZMESH_OK);
	assert(ag.current_intent.roam_11r != ft);
	setenv("ZMESH_MANAGED_IFACES", "managed", 1);
	assert(deliver("resume") == ZMESH_OK);
	struct zmesh_ext_radio_cfg_msg radio = { .mask = ZMESH_EXT_RCFG_HAS_CHANNEL };
	assert(zwrt_apply_ext_radio_cfg(&radio, NULL, 0) == ZMESH_ERR_NOENT);
	radio.band_bit = 2;
	setenv("FAIL_COMMIT", "1", 1);
	assert(zwrt_apply_ext_radio_cfg(&radio, NULL, 0) == ZMESH_ERR_IO);
	unsetenv("FAIL_COMMIT");
	assert(zwrt_apply_ext_radio_cfg(&radio, NULL, 0) == ZMESH_OK);
	struct zmesh_radio_cfg_set settings = { .present = true };
	bool write = false;
	assert(plan_radios(&settings, 3, &write) == 1 && write);
	assert(g_plan[2].act[OPT_DISABLED] == RP_RESTORE);
	assert(g_plan[1].act[OPT_DISABLED] == RP_KEEP);
	return 0;
}
