import os
import tempfile
import unittest
from pathlib import Path

from iphone7_port.core import PortError, Project
from iphone7_port.kernel import pinned
from iphone7_port.survey import classify

ROOT = Path(__file__).resolve().parents[1]


class TargetSelectionTests(unittest.TestCase):
    def setUp(self):
        self.saved = os.environ.pop('SEVENUP_TARGET', None)

    def tearDown(self):
        os.environ.pop('SEVENUP_TARGET', None)
        if self.saved is not None:
            os.environ['SEVENUP_TARGET'] = self.saved

    def test_default_target_keeps_the_original_16_1_layout(self):
        project = Project(ROOT)
        self.assertEqual(project.target, '20B82')
        self.assertFalse(project.research)
        self.assertEqual(project.work, ROOT / 'work')
        self.assertEqual(project.profile_path('maggie-abi.json'), ROOT / 'profiles/maggie-abi.json')
        self.assertEqual(project.profile['target']['build'], '20B82')

    def test_ios17_target_is_isolated_and_research_only(self):
        project = Project(ROOT, '21A329')
        self.assertTrue(project.research)
        self.assertEqual(project.profile['target']['build'], '21A329')
        self.assertEqual(project.work, ROOT / 'work/targets/21A329')
        ipad = next(s for s in project.sources if s['role'] == 'ipad_target')
        self.assertEqual((ipad['product'], ipad['build']), ('iPad7,5', '21A329'))

    def test_environment_selects_target(self):
        os.environ['SEVENUP_TARGET'] = '21A329'
        self.assertEqual(Project(ROOT).target, '21A329')

    def test_build_specific_profiles_never_fall_back_to_16_1(self):
        project = Project(ROOT, '21A329')
        with self.assertRaisesRegex(PortError, 'has not been ported'):
            project.profile_path('maggie-abi.json')
        self.assertEqual(project.profile_path('stock-resources.json'), ROOT / 'profiles/stock-resources.json')

    def test_unknown_and_unsafe_targets_are_rejected(self):
        for name in ('missing', '../profiles'):
            with self.assertRaises(PortError):
                Project(ROOT, name)

    def test_unported_stages_are_marked(self):
        from iphone7_port.core import load_json
        stages = load_json(Project(ROOT, '21A329').profile_path('kernel-stages.json'))['stages']
        self.assertTrue(stages and all(s['ported'] is False and s['output_raw_sha256'] is None for s in stages))


class ResearchHashTests(unittest.TestCase):
    def project(self, temp, target):
        project = Project(ROOT, target)
        project.work = Path(temp)
        return project

    def test_pinned_hash_is_still_enforced(self):
        with tempfile.TemporaryDirectory() as temp:
            project = self.project(temp, '21A329')
            with self.assertRaisesRegex(PortError, 'mismatch'):
                pinned(project, 'a' * 64, 'b' * 64, 'k', 'mismatch')

    def test_unpinned_hash_is_recorded_only_for_research(self):
        with tempfile.TemporaryDirectory() as temp:
            research = self.project(temp, '21A329')
            self.assertFalse(pinned(research, None, 'c' * 64, 'kernel/x', 'unused'))
            self.assertTrue((Path(temp) / 'research-observed.json').is_file())
            stock = self.project(temp, '20B82')
            with self.assertRaises(PortError):
                pinned(stock, None, 'c' * 64, 'kernel/x', 'unused')


class SurveyTests(unittest.TestCase):
    def kernels(self, target, donor):
        return {'ipad_target': {'kexts': dict.fromkeys(target, {})},
                'iphone8_donor': {'kexts': dict.fromkeys(donor, {})}}

    def test_verdicts(self):
        amp, slot = 'com.apple.driver.AppleCS35L26Amp', 'com.apple.driver.AppleOrion'
        cases = [(([slot], [amp]), 'PORTABLE'), (([slot, amp], [amp]), 'NATIVE'),
                 (([slot], []), 'BLOCKED'), (([], [amp]), 'NEW SLOT')]
        for (target, donor), verdict in cases:
            row = classify('AU3', 'iphone8_donor', amp, slot, self.kernels(target, donor))
            self.assertTrue(row['verdict'].startswith(verdict), row)


if __name__ == '__main__':
    unittest.main()
