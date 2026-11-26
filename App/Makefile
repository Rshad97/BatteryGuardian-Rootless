include $(THEOS)/makefiles/common.mk
APPLICATION_NAME = BatteryGuardian
BatteryGuardian_ARCHS = arm64
BatteryGuardian_FILES = $(wildcard *.m) $(wildcard ../Core/*.m) ../Core/Policy.c
BatteryGuardian_CFLAGS = -fobjc-arc -Wall -I../Core
BatteryGuardian_FRAMEWORKS = UIKit Foundation IOKit UserNotifications AudioToolbox UniformTypeIdentifiers
BatteryGuardian_LIBRARIES = sqlite3
BatteryGuardian_CODESIGN_FLAGS = -SApp.entitlements
include $(THEOS_MAKE_PATH)/application.mk
