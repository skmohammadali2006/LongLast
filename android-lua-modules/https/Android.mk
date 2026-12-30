LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)

LOCAL_MODULE := https
LOCAL_MODULE_FILENAME := libhttps
LOCAL_SRC_FILES := https.c
LOCAL_C_INCLUDES := $(LOCAL_PATH)/../../LuaJIT-2.1/src
LOCAL_SHARED_LIBRARIES := liblove
LOCAL_LDLIBS := -ldl -llog

include $(BUILD_SHARED_LIBRARY)
