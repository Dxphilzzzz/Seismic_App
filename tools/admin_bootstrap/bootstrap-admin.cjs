// Create the admin account of the web and mobile apps, or change its password.
//
//   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\outside\repo\service-account.json"
//   $env:FIREBASE_PROJECT_ID = "seismic-monitoring-system"
//   npm run bootstrap -- --set-password    # asks for the password (not shown)
//   npm run bootstrap                      # only makes sure of the admin claim
//
// On the website this account is the username "SIM" (Seismic-web useAuth.ts).

const readline = require('node:readline');
const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const email = process.env.DEFAULT_ADMIN_EMAIL || 'admin@seismic.app';
const projectId = process.env.FIREBASE_PROJECT_ID;
const setPassword = process.argv.includes('--set-password');

/** Ask without showing the typed characters. */
function ask(question) {
  return new Promise((resolve) => {
    const rl = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: true });
    rl.question(question, (answer) => {
      rl.close();
      process.stdout.write('\n');
      resolve(answer);
    });
    rl._writeToOutput = () => {};
  });
}

async function askPassword() {
  const password = await ask('New admin password (nothing shows while you type): ');
  if (password.length < 8) throw new Error('Use at least 8 characters.');
  if ((await ask('Type it again: ')) !== password) throw new Error('The two passwords are not the same. Nothing changed.');
  return password;
}

async function main() {
  if (!projectId) {
    throw new Error('Set FIREBASE_PROJECT_ID before provisioning the account.');
  }

  initializeApp({
    credential: applicationDefault(),
    projectId,
  });

  const auth = getAuth();
  const typed = setPassword ? await askPassword() : null;
  let user;

  try {
    user = await auth.getUserByEmail(email);
    console.log(`Using existing Firebase Auth user: ${email}`);
    if (typed) {
      await auth.updateUser(user.uid, { password: typed });
      console.log('Password changed.');
    }
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }

    const password = typed || process.env.DEFAULT_ADMIN_PASSWORD;
    if (!password || password.length < 6) {
      throw new Error(
        'New account: run again with --set-password.',
      );
    }

    user = await auth.createUser({
      email,
      password,
    });
    console.log(`Created Firebase Auth user: ${email}`);
  }

  await auth.setCustomUserClaims(user.uid, {
    ...user.customClaims,
    admin: true,
  });
  console.log('Granted the admin custom claim.');
}

main().catch((error) => {
  console.error('Admin account provisioning failed:', error.message || error);
  process.exitCode = 1;
});
