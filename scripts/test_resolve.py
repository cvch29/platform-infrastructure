import unittest

import resolve


def unit(deps=(), reading=()):
    return {"dependencies": set(deps), "reading": set(reading)}


E = "environments/"
UNITS = {
    E + "shared/registry": unit(reading=["root.hcl", "stacks/registry/main.tf"]),
    E + "dev/foundation": unit(reading=["root.hcl", "environments/dev/env.hcl", "stacks/foundation/main.tf"]),
    E + "dev/aks": unit([E + "dev/foundation", E + "shared/registry"], ["root.hcl", "environments/dev/env.hcl", "stacks/aks/main.tf"]),
    E + "dev/identities": unit([E + "dev/aks"], ["root.hcl", "environments/dev/env.hcl"]),
    E + "qa/aks": unit([E + "shared/registry"], ["root.hcl", "stacks/aks/main.tf"]),
    E + "qa/tribus": unit([E + "qa/aks"], ["root.hcl", "stacks/tribus/main.tf"]),
}


class Resolve(unittest.TestCase):
    def check(self, files, *expected):
        self.assertEqual(resolve.changed(files, UNITS), {E + e for e in expected})

    def test_changed(self):
        self.check(["stacks/aks/main.tf"], "dev/aks", "qa/aks", "dev/identities", "qa/tribus")
        self.check(["environments/qa/aks/terragrunt.hcl"], "qa/aks", "qa/tribus")
        self.check(["environments/dev/env.hcl"], "dev/foundation", "dev/aks", "dev/identities")
        self.check(["policy/main.rego"], "dev/foundation", "dev/aks", "dev/identities")
        self.check(["environments/dev/terraform.tfvars"], "dev/foundation", "dev/aks", "dev/identities")
        self.check(["catalog/tribus.json"], "qa/tribus")
        self.check(["environments/qa/tribus/registro.json"], "qa/tribus")
        self.check(["README.md"])
        self.assertEqual(resolve.changed(["root.hcl"], UNITS), set(UNITS))

    def test_dependents(self):
        self.check(["stacks/registry/main.tf"], "shared/registry", "dev/aks", "qa/aks", "dev/identities", "qa/tribus")

    def test_select(self):
        self.assertEqual(resolve.select("dev", "aks", UNITS), {E + "dev/aks"})
        self.assertEqual(len(resolve.select("dev", "all", UNITS)), 3)
        with self.assertRaises(SystemExit):
            resolve.select("qa", "apim", UNITS)

    def test_layers(self):
        out = resolve.outputs({u for u in UNITS if "/dev/" in u}, UNITS)
        self.assertEqual(out["layers"]["dev"], {"1": ["foundation"], "2": ["aks"], "3": ["identities"]})
        self.assertEqual(out["layers"]["qa"], {"1": [], "2": [], "3": []})
        self.assertEqual([m["stack"] for m in out["matrix"]], ["foundation", "aks", "identities"])


if __name__ == "__main__":
    unittest.main()
