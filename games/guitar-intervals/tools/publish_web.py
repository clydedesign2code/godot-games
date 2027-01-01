"""Build the guitar prototype and publish its static files to the project's Pages branch."""
import argparse
import filecmp
import hashlib
import http.client
import re
import shutil
import subprocess
import tempfile
import textwrap
import time
from pathlib import Path
from urllib.error import URLError
from urllib.request import Request, urlopen


GAME = Path(__file__).resolve().parents[1]
REMOTE = "https://github.com/clydedesign2code/godot-games.git"
BRANCH = "gh-pages"
URL = "https://clydedesign2code.github.io/godot-games/guitar-intervals/"
FILES = ("index.html", "index.js", "index.wasm", "index.pck", "index.png",
         "index.audio.worklet.js", "index.audio.position.worklet.js", "licenses.txt")
# Godot also resolves both audio worklets relative to Engine.load's base path.
RUNTIME_FILES = tuple(name for name in FILES if name.endswith((".js", ".wasm")))

# Run only inside Godot's failure notice. Keep the original error visible while
# offline and never retry in a loop. The page's <base> can point to a retired
# build, so resolve the release marker against the landing URL explicitly.
RETRY = r"""
        document.getElementById('status-splash')?.remove();
        statusOverlay.style.background = '#171e1b';
        statusNotice.style.cssText = 'display:block;background:#eeeee6;color:#242821;' +
            'border:0;padding:24px;overflow-wrap:anywhere;line-height:1.6';
        const title = document.createElement('strong');
        title.style.display = 'block';
        title.textContent = '指板載入失敗';
        statusNotice.prepend(title);
        const retry = document.createElement('button');
        retry.type = 'button';
        retry.id = 'retry-release';
        retry.textContent = '重新載入最新版';
        retry.style.cssText = 'background:#f07845;color:#171e1b;border:0;border-radius:5px;' +
            'min-height:44px;padding:0 20px;margin-top:12px;font:600 16px system-ui;cursor:pointer';
        const hint = document.createElement('div');
        hint.setAttribute('role', 'status');
        statusNotice.append(retry, hint);
        retry.onclick = async () => {
            retry.disabled = true;
            hint.textContent = '正在確認最新版本…';
            const controller = new AbortController();
            const timer = setTimeout(() => controller.abort(), 10000);
            try {
                const page = new URL(window.location.href);
                const response = await fetch(new URL('build.txt', page), {
                    cache: 'no-store', signal: controller.signal,
                });
                const version = (await response.text()).trim();
                if (!response.ok || !/^[a-f0-9]{16}$/.test(version)) throw new Error();
                page.searchParams.set('v', version);
                page.searchParams.set('retry', Date.now());
                window.location.replace(page.href);
            } catch {
                hint.textContent = '暫時無法取得最新版，請確認網路後再試。';
                retry.disabled = false;
            } finally {
                clearTimeout(timer);
            }
        };
"""


def landing_shell(shell):
    """Hook the Godot 4.6.2 failure UI, even if index.js itself is gone."""
    engine = "const engine = new Engine(GODOT_CONFIG);"
    features = "const missing = Engine.getMissingFeatures("
    notice = "setStatusMode('notice');"
    start = "engine.startGame("
    markers = ("<head>", engine, features, notice, start)
    if "<base " in shell or any(shell.count(tag) != 1 for tag in markers):
        raise ValueError("Unexpected Godot Web shell. Check the release paths and recovery UI.")
    resume = (GAME / "tools/resume_download.js").read_text()
    # Construct the engine inside the loader, after its failure UI is available.
    # Godot 4.6.2's init() doesn't forward an HTTP failure from the WASM fetch.
    # Observe the same streaming response first so a 404 reaches the notice.
    guarded = """if (typeof Engine === 'undefined') {
            displayFailureNotice('無法載入指板程式（index.js）。');
            return;
        }
        const engine = new Engine(GODOT_CONFIG);
        function startGame(options) {
            const exe = GODOT_CONFIG.executable;
            const runtime = document.querySelector('meta[name="godot-runtime"]')?.content || exe;
            // In 4.6.2 a dropped connection after HTTP 200 rejects the reader
            // inside getTrackedResponse, leaving the loading promise pending.
            let onInterrupted;
            const interrupted = new Promise((resolve, reject) => {
                onInterrupted = ({ reason }) => {
                    if (reason instanceof TypeError && /network|fetch|load failed/i.test(reason.message)) {
                        reject(new Error('下載中斷，請確認網路後重試。'));
                    }
                };
                window.addEventListener('unhandledrejection', onInterrupted);
            });
            const sizes = GODOT_CONFIG.fileSizes;
            const loading = withResume(runtime + '.wasm', sizes[exe + '.wasm'],
                () => Engine.load(runtime, sizes[exe + '.wasm'])).then(() =>
                withResume(exe + '.pck', sizes[exe + '.pck'], () => engine.startGame(options)));
            return Promise.race([loading, interrupted]).finally(() => {
                window.removeEventListener('unhandledrejection', onInterrupted);
            });
        }
        """
    return (shell.replace(engine, "")
            .replace(start, "startGame(")
            .replace(features, textwrap.indent(resume, "        ") + "\n        " + guarded + features)
            .replace(notice, notice + RETRY))


def runtime_version(html, version):
    """Older releases always loaded the engine from their own directory."""
    match = re.search(r'<meta name="godot-runtime" content="\.\./([a-f0-9]{16})/index">', html)
    return match.group(1) if match else version


def deploy(build, checkout):
    shell = landing_shell((build / "index.html").read_text())
    digest = hashlib.sha256()
    for name in FILES:
        digest.update(hashlib.sha256((build / name).read_bytes()).digest())
    # A change to the landing page must invalidate a cached URL even if the
    # exported runtime and pack are unchanged.
    digest.update(hashlib.sha256(shell.encode()).digest())
    version = digest.hexdigest()[:16]

    def git(*args, **kwargs):
        return subprocess.run(["git", *args], cwd=checkout, check=True, **kwargs)

    git("init", "-q", "-b", BRANCH)
    git("remote", "add", "origin", REMOTE)
    remote_branch = git("ls-remote", "--heads", "origin", "refs/heads/" + BRANCH,
                        stdout=subprocess.PIPE, text=True).stdout
    if remote_branch:
        # A previous Pages fetch may already contain the exact deployed commit.
        # Reuse it instead of downloading the WebAssembly runtime again.
        head = remote_branch.split()[0]
        cached = subprocess.run(["git", "cat-file", "-e", head + "^{commit}"], cwd=GAME,
                                stderr=subprocess.DEVNULL).returncode == 0
        if cached:
            root = git("-C", str(GAME), "rev-parse", "--show-toplevel",
                       capture_output=True, text=True).stdout.strip()
            git("fetch", "-q", "--depth=1", "--no-tags", root, head)
        else:
            git("fetch", "-q", "--depth=1", "origin", "refs/heads/" + BRANCH)
        git("merge", "--ff-only", "FETCH_HEAD")

    if not stage_release(build, checkout / "guitar-intervals", shell, version):
        return version
    (checkout / ".nojekyll").touch()
    git("add", "--", ".nojekyll", "guitar-intervals/")
    git("-c", "user.name=Fret Relations Web", "-c", "user.email=web@fret-relations.invalid",
        "commit", "-q", "-m", "Publish guitar prototype " + version)
    git("push", "origin", "HEAD:refs/heads/" + BRANCH)
    return version


def stage_release(build, site, shell, version):
    marker = site / "build.txt"
    if site.exists() and not marker.is_file():
        raise RuntimeError("The Pages directory already has content from another publisher.")
    previous = marker.read_text().strip() if marker.exists() else ""
    if previous == version:
        return False
    if previous and not re.fullmatch(r"[a-f0-9]{16}", previous):
        raise ValueError("Invalid previous release marker")
    releases = site / "builds"
    target = releases / version
    target.mkdir(parents=True, exist_ok=True)
    for name in FILES:
        shutil.copyfile(build / name, target / name)
    # Keep one stable engine URL across lesson edits. Each export still works
    # on its own and the pack always comes from the current <base>.
    landing = site / "index.html"
    old_runtime = runtime_version(landing.read_text(), previous) if landing.is_file() else previous
    origin = releases / old_runtime
    head = f'<head>\n\t<base href="./builds/{version}/">'
    if old_runtime and all((origin / name).is_file() and
                           filecmp.cmp(origin / name, target / name, shallow=False)
                           for name in RUNTIME_FILES):
        head += f'\n\t<meta name="godot-runtime" content="../{old_runtime}/index">'
    landing.write_text(shell.replace("<head>", head, 1))
    marker.write_text(version + "\n")
    # Keep the last landing page's dependencies through an engine upgrade too.
    for folder in releases.iterdir():
        if (folder.name not in {previous, version, old_runtime}
                and re.fullmatch(r"[a-f0-9]{16}", folder.name) and folder.is_dir()):
            shutil.rmtree(folder)
    return True


def verify_live(build, version):
    pack_hash = hashlib.sha256((build / "index.pck").read_bytes()).digest()
    base = f"builds/{version}/"
    deadline = time.monotonic() + 360
    last_error = "waiting for the new landing page"
    print("Checking the live Pages deployment…", flush=True)
    while time.monotonic() < deadline:
        try:
            with urlopen(URL + "?v=" + version, timeout=15) as response:
                html = response.read()
                if f'<base href="./{base}">'.encode() not in html or b"retry-release" not in html:
                    raise ValueError("the previous version is still being served")
            with urlopen(URL + "build.txt?v=" + version, timeout=15) as response:
                if response.read().strip() != version.encode():
                    raise ValueError("the release marker still points to a different version")
            with urlopen(URL + base + "index.pck", timeout=30) as response:
                if hashlib.sha256(response.read()).digest() != pack_hash:
                    raise ValueError("the deployed Godot pack differs from the export")
            runtime = runtime_version(html.decode(), version)
            request = Request(URL + f"builds/{runtime}/index.wasm", headers={"Range": "bytes=0-3"})
            with urlopen(request, timeout=15) as response:
                if response.headers.get_content_type() != "application/wasm" or response.read(4) != b"\x00asm":
                    raise ValueError("the server did not return the WebAssembly runtime")
            print(f"Verified: {URL}?v={version}")
            return
        except (URLError, TimeoutError, http.client.HTTPException, ValueError) as error:
            last_error = str(error)
            time.sleep(6)
    raise SystemExit("Push succeeded but Pages verification timed out: " + last_error)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, help="Publish an already-tested Web export")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="fr12-pages-") as scratch:
        work = Path(scratch)
        build = options.build_dir or work / "export"
        if options.build_dir is None:
            subprocess.run([GAME / "tools/build_web.sh", build], check=True)
        repo = work / "pages"
        repo.mkdir()
        verify_live(build, deploy(build, repo))
