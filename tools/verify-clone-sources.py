#!/usr/bin/env python3
"""Verify that installer source dependencies are bundled and portable."""
import importlib.util
import io
from pathlib import Path
import tarfile
import tempfile
import unittest
from unittest.mock import patch

import newstuff_style

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('export_installer', ROOT / 'tools/export-installer.py')
exporter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(exporter)
REQUIRED = {
    'desktop/components/library': ('CMakeLists.txt', 'plugin.cpp', 'qml/qmldir',
                                   'native/glass-material/glassrim.cpp'),
    'tools/motion-lab': ('palettes.json',),
    'apps/qrca': ('override.json', 'qrca-26.08.3/CMakeLists.txt', 'launch.py'),
    'apps/merkuro': ('scheduleweather.h', 'scheduleweather.cpp', 'accountdialogs.cpp',
                     'qml/SequoiaToday.qml'),
}


class CloneSourcesTests(unittest.TestCase):
    def test_sources_are_bundled(self):
        self.assertEqual(set(REQUIRED), set(exporter.EMBEDDED_SOURCES))
        for name, required in REQUIRED.items():
            directory = ROOT / name
            with self.subTest(source=name):
                self.assertFalse(directory.is_symlink(), f'{name} must be a real directory in Git')
                self.assertTrue(directory.is_dir())
                for relative in required:
                    self.assertTrue((directory / relative).is_file(), f'{name}/{relative}')

    def test_export_includes_sources_without_external_links_or_builds(self):
        buffer = io.BytesIO()
        with tarfile.open(fileobj=buffer, mode='w') as archive:
            for name in REQUIRED:
                archive.add(ROOT / name, arcname=exporter.NAME + '/' + name, filter=exporter.include)
        buffer.seek(0)
        with tarfile.open(fileobj=buffer) as archive:
            for name, required in REQUIRED.items():
                self.assertTrue(archive.getmember(exporter.NAME + '/' + name).isdir())
                for relative in required:
                    self.assertTrue(archive.getmember(exporter.NAME + '/' + name + '/' + relative).isfile())
            for member in archive.getmembers():
                self.assertFalse(any(part.startswith('.build') or part in ('dist', '__pycache__', '.git')
                                     for part in Path(member.name).parts), member.name)
                if member.issym():
                    relative = Path(member.name).relative_to(exporter.NAME)
                    self.assertTrue((ROOT / relative).resolve(strict=True).is_relative_to(ROOT), member.name)

    def test_missing_library_fails_before_cmake(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with patch.object(newstuff_style.subprocess, 'run') as run:
                with self.assertRaisesRegex(RuntimeError, 'Restore desktop/components/library'):
                    newstuff_style.build(root, root / 'qml', {}, None)
                run.assert_not_called()

    def test_incomplete_export_preserves_existing_archive(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'desktop/components').mkdir(parents=True)
            (root / 'desktop/components/library').symlink_to('../../../missing-library')
            output = root / 'installer.tar.xz'
            output.write_bytes(b'previous archive')
            with patch.object(exporter, 'ROOT', root), \
                 patch.object(exporter, 'PAYLOAD', ('desktop',)), \
                 patch('sys.argv', ['export-installer.py', '--output', str(output)]):
                with self.assertRaisesRegex(RuntimeError, 'Missing embedded installer source'):
                    exporter.main()
            self.assertEqual(output.read_bytes(), b'previous archive')


if __name__ == '__main__':
    unittest.main()
