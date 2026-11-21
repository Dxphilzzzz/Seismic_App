const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const email = process.env.DEFAULT_ADMIN_EMAIL || 'admin@seismic.app';
const projectId = process.env.FIREBASE_PROJECT_ID;

async function main() {
  if (!projectId) {
    throw new Error('Set FIREBASE_PROJECT_ID before provisioning the account.');
  }

  initializeApp({
    credential: applicationDefault(),
    projectId,
  });

  const auth = getAuth();
  let user;

  try {
    user = await auth.getUserByEmail(email);
    console.log(`Using existing Firebase Auth user: ${email}`);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }

    const password = process.env.DEFAULT_ADMIN_PASSWORD;
    if (!password || password.length < 6) {
      throw new Error(
        'For a new account, set DEFAULT_ADMIN_PASSWORD to at least 6 characters.',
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
  console.error('Admin account provisioning failed:', error);
  process.exitCode = 1;
});
