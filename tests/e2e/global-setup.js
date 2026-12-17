import { execFileSync } from 'node:child_process'

export default function globalSetup() {
  execFileSync('pwsh', ['-NoProfile', '-File', 'tests/e2e/build-dashboards.ps1'], {
    stdio: 'inherit',
  })
}
