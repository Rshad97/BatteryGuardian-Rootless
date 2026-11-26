include $(THEOS)/makefiles/common.mk
BUNDLE_NAME = BGModule
BGModule_FILES = Module.m ../Core/Common.m ../Core/PreferencesManager.m ../Core/BatteryAnalytics.m ../Core/Policy.c
BGModule_CFLAGS = -fobjc-arc -Wall -I../Core -DBGStore=BGCCStore
BGModule_INSTALL_PATH = /Library/ControlCenter/Bundles
BGModule_FRAMEWORKS = UIKit Foundation
BGModule_PRIVATE_FRAMEWORKS = ControlCenterUIKit
BGModule_LIBRARIES = sqlite3
include $(THEOS_MAKE_PATH)/bundle.mk
