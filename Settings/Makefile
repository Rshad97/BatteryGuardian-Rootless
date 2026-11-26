include $(THEOS)/makefiles/common.mk
BUNDLE_NAME = BGPrefs
BGPrefs_FILES = Root.m ../Core/Common.m ../Core/PreferencesManager.m ../Core/BatteryAnalytics.m ../Core/Policy.c
BGPrefs_CFLAGS = -fobjc-arc -Wall -I../Core
BGPrefs_INSTALL_PATH = /Library/PreferenceBundles
BGPrefs_FRAMEWORKS = UIKit Foundation
BGPrefs_PRIVATE_FRAMEWORKS = Preferences
BGPrefs_LIBRARIES = sqlite3
include $(THEOS_MAKE_PATH)/bundle.mk
