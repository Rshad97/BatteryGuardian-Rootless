export ARCHS = arm64 arm64e
export TARGET = iphone:clang:16.5:17.0
export THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = BGObserver
BGObserver_FILES = Monitor.m $(wildcard Core/*.m) Core/Policy.c
BGObserver_CFLAGS = -fobjc-arc -Wall
BGObserver_FRAMEWORKS = UIKit Foundation IOKit UserNotifications AudioToolbox
BGObserver_LIBRARIES = sqlite3
include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS = App Settings ControlCenter Helper
include $(THEOS_MAKE_PATH)/aggregate.mk
