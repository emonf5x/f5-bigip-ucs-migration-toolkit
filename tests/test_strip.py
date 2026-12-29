import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "scripts"))
import ucs_strip_platform_config as strip  # noqa: E402

SAMPLE = '''net interface 1.1 {
    media-fixed 10000T-FD
}
net trunk DATA_TRUNK {
    interfaces {
        1.2
        1.3
    }
    lacp enabled
}
net stp /Common/cist {
    interfaces {
        1.4 {
            external-path-cost 2000
        }
    }
    trunks {
        DATA_TRUNK
    }
    vlans {
        /Common/HA_VLAN
        /Common/APP_VLAN
    }
}
net vlan /Common/HA_VLAN {
    description "HA { interface }"
    interfaces {
        1.4 { }
    }
    sflow {
        poll-interval-global no
    }
    tag 4094
}
net vlan /Common/APP_VLAN {
    interfaces {
        DATA_TRUNK {
            tagged
        }
    }
    tag 192
}
net self /Common/app_self {
    address 10.0.0.1/24
    vlan /Common/APP_VLAN
}
'''


class StripTest(unittest.TestCase):
    def setUp(self):
        self.out, self.summary = strip.strip_conf(SAMPLE)

    def test_trunks_and_interfaces_gone(self):
        for text in ("net trunk", "net interface", "interfaces {", "trunks {",
                     "DATA_TRUNK", "1.4"):
            self.assertNotIn(text, self.out)

    def test_vlans_tags_and_other_objects_kept(self):
        for text in ("net vlan /Common/HA_VLAN", "tag 4094", "tag 192",
                     "net vlan /Common/APP_VLAN", "net self /Common/app_self",
                     "vlan /Common/APP_VLAN", "poll-interval-global no",
                     '"HA { interface }"'):
            self.assertIn(text, self.out)

    def test_stp_vlans_list_kept(self):
        self.assertIn("vlans {\n        /Common/HA_VLAN", self.out)

    def test_braces_balanced_quote_aware(self):
        o, c = strip.count_braces(self.out)
        self.assertEqual(o, c)

    def test_idempotent(self):
        again, summary = strip.strip_conf(self.out)
        self.assertEqual(again, self.out)
        self.assertEqual(sum(summary.values()), 0)

    def test_counts(self):
        self.assertEqual(self.summary["net trunk"], 1)
        self.assertEqual(self.summary["net interface"], 1)


if __name__ == "__main__":
    unittest.main()
