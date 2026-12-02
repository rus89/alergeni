// ABOUTME: Prints the app's Google Play visibility score with the vendored aso library.
// ABOUTME: Optional network tool; npm install inside tool/aso is required first.
'use strict'

const appId = process.argv[2]
const country = process.argv[3] || 'rs'
if (!appId) {
  console.error('usage: node score-app.js <package-name> [country]')
  process.exit(2)
}

const aso = require('./index.js')
const gplay = aso('gplay', { country })
gplay.visibility({ appId }).then((score) => {
  console.log(JSON.stringify(score, null, 2))
}).catch((err) => {
  console.error(err.message)
  process.exit(1)
})
