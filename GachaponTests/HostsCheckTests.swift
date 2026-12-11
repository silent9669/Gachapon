// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Testing
@testable import Gachapon

@Test func hostsCheckFindsRedirectedPublisherDomains() {
    let text = """
        127.0.0.1 localhost
        # 0.0.0.0 globaldp-prod-os01.zenlesszonezero.com
        0.0.0.0 globaldp-prod-os01.zenlesszonezero.com dispatchosglobal.yuanshen.com # leftover
        0.0.0.0 example.com notmihoyo.com
        0.0.0.0 log-upload-os.hoyoverse.com overseauspider.yuanshen.com
        """
    #expect(HostsCheck.redirectedHosts(in: text) == ["globaldp-prod-os01.zenlesszonezero.com", "dispatchosglobal.yuanshen.com"])
}
