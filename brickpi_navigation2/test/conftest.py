"""Make the package and the generated gRPC code importable without building the workspace."""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(__file__), '..')
sys.path.insert(0, ROOT)

try:
    import brickpi_nav_api  # noqa: F401  (already built and on the path)
except ImportError:
    _gen = tempfile.mkdtemp(prefix='brickpi_nav_api_')
    subprocess.run(['protoc', '-I', os.path.join(ROOT, 'proto'), f'--python_out={_gen}', f'--grpc_out={_gen}',
                    '--plugin=protoc-gen-grpc=' + subprocess.check_output(
                        ['which', 'grpc_python_plugin'], text=True).strip(),
                    os.path.join(ROOT, 'proto', 'brickpi_nav_api', 'nav.proto')], check=True)
    sys.path.insert(0, _gen)
