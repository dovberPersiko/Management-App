FIREBASE_CLI ?= npm --prefix Backend/rules-tests exec --offline -- firebase
FIREBASE_LOCAL_PROJECT ?= demo-dedications-local

.PHONY: admin-build build check firebase-emulators firebase-repositories-test firebase-rules-install firebase-rules-test firebase-seed firebase-validate format lint project test

build:
	swift build

test:
	swift test

admin-build:
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme DedicationsAdmin \
		-destination 'generic/platform=iOS Simulator' \
		-derivedDataPath '$(CURDIR)/.build/DerivedData' \
		CODE_SIGNING_ALLOWED=NO \
		build

lint:
	xcrun swift-format lint --recursive Sources Tests Apps

format:
	xcrun swift-format format --in-place --recursive Sources Tests Apps

project:
	xcodegen generate

firebase-emulators:
	$(FIREBASE_CLI) emulators:start \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore

firebase-validate:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only firestore \
		'true'

firebase-rules-install:
	npm --prefix Backend/rules-tests install

firebase-rules-test:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore \
		'npm --prefix Backend/rules-tests test'

firebase-repositories-test:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore \
		'DEDICATIONS_RUN_FIREBASE_INTEGRATION_TESTS=1 swift test --filter FirebaseRepositoriesIntegrationTests'

firebase-seed:
	FIREBASE_PROJECT_ID=$(FIREBASE_LOCAL_PROJECT) \
		FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
		node Backend/seed/seed-firestore.mjs

check: lint test admin-build
