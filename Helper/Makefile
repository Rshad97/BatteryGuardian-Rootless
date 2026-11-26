include $(THEOS)/makefiles/common.mk
TOOL_NAME = bgrestore
bgrestore_ARCHS = arm64
bgrestore_FILES = main.m ../Core/Common.m ../Core/BatteryAnalytics.m
bgrestore_CFLAGS = -fobjc-arc -Wall -I../Core
bgrestore_FRAMEWORKS = UIKit Foundation
bgrestore_LIBRARIES = sqlite3
bgrestore_INSTALL_PATH = /usr/libexec/batteryguardian
include $(THEOS_MAKE_PATH)/tool.mk
