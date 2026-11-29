import { execSync } from 'node:child_process'

export default function globalSetup() {
  execSync('bin/rails runner -e test e2e/seed.rb', { cwd: process.cwd(), stdio: 'inherit' })
}
