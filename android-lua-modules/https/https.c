#include <dlfcn.h>
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"

typedef void *(*fn_get_env)(void);
typedef void *(*fn_get_act)(void);

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static fn_get_env p_get_env = NULL;
static fn_get_act p_get_act = NULL;
static jclass g_cls = NULL;
static jmethodID g_mid = NULL;

static int ensure_jni_ready(JNIEnv **out_env, const char **out_err) {
    pthread_mutex_lock(&g_lock);

    if (!p_get_env || !p_get_act) {
        p_get_env = (fn_get_env)dlsym(RTLD_DEFAULT, "SDL_AndroidGetJNIEnv");
        p_get_act = (fn_get_act)dlsym(RTLD_DEFAULT, "SDL_AndroidGetActivity");
    }
    if (!p_get_env || !p_get_act) {
        pthread_mutex_unlock(&g_lock);
        *out_err = "SDL Android JNI symbols unavailable";
        return 0;
    }

    JNIEnv *env = (JNIEnv *)p_get_env();
    if (!env) {
        pthread_mutex_unlock(&g_lock);
        *out_err = "Could not obtain JNIEnv";
        return 0;
    }

    if (!g_cls || !g_mid) {
        jobject act = (jobject)p_get_act();
        if (!act) {
            pthread_mutex_unlock(&g_lock);
            *out_err = "SDL Activity unavailable";
            return 0;
        }
        jclass act_cls = (*env)->GetObjectClass(env, act);
        jmethodID get_cl = act_cls ? (*env)->GetMethodID(env, act_cls, "getClassLoader", "()Ljava/lang/ClassLoader;") : NULL;
        jobject cl = get_cl ? (*env)->CallObjectMethod(env, act, get_cl) : NULL;
        jclass cl_cls = cl ? (*env)->GetObjectClass(env, cl) : NULL;
        jmethodID load_cls = cl_cls ? (*env)->GetMethodID(env, cl_cls, "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;") : NULL;
        jstring cls_name = load_cls ? (*env)->NewStringUTF(env, "org.longlast.https.LongLastHttps") : NULL;
        jclass local_cls = cls_name ? (jclass)(*env)->CallObjectMethod(env, cl, load_cls, cls_name) : NULL;

        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
            local_cls = NULL;
        }
        if (local_cls) {
            jmethodID mid = (*env)->GetStaticMethodID(
                env,
                local_cls,
                "request",
                "(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;I)[Ljava/lang/String;"
            );
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
                mid = NULL;
            }
            if (mid) {
                g_cls = (jclass)(*env)->NewGlobalRef(env, local_cls);
                g_mid = mid;
            }
            (*env)->DeleteLocalRef(env, local_cls);
        }
        if (cls_name) (*env)->DeleteLocalRef(env, cls_name);
        if (cl_cls) (*env)->DeleteLocalRef(env, cl_cls);
        if (cl) (*env)->DeleteLocalRef(env, cl);
        if (act_cls) (*env)->DeleteLocalRef(env, act_cls);
        (*env)->DeleteLocalRef(env, act);

        if (!g_cls || !g_mid) {
            pthread_mutex_unlock(&g_lock);
            *out_err = "LongLastHttps Java class not found";
            return 0;
        }
    }

    pthread_mutex_unlock(&g_lock);
    *out_env = env;
    return 1;
}

static char *dup_headers(lua_State *L, int opts_idx) {
    luaL_Buffer buf;
    luaL_buffinit(L, &buf);
    if (lua_istable(L, opts_idx)) {
        lua_getfield(L, opts_idx, "headers");
        if (lua_istable(L, -1)) {
            lua_pushnil(L);
            while (lua_next(L, -2) != 0) {
                if (lua_type(L, -2) == LUA_TSTRING && lua_type(L, -1) == LUA_TSTRING) {
                    const char *k = lua_tostring(L, -2);
                    const char *v = lua_tostring(L, -1);
                    if (k && v && !strchr(k, '\n') && !strchr(k, '\r') && !strchr(v, '\n') && !strchr(v, '\r')) {
                        luaL_addstring(&buf, k);
                        luaL_addstring(&buf, ": ");
                        luaL_addstring(&buf, v);
                        luaL_addchar(&buf, '\n');
                    }
                }
                lua_pop(L, 1);
            }
        }
        lua_pop(L, 1);
    }
    luaL_pushresult(&buf);
    const char *s = lua_tostring(L, -1);
    char *copy = s ? strdup(s) : strdup("");
    lua_pop(L, 1);
    return copy;
}

static int l_https_request(lua_State *L) {
    const char *url = luaL_checkstring(L, 1);
    const char *method = NULL;
    const char *body = "";
    int timeout_ms = 10000;
    char *headers = NULL;

    if (lua_istable(L, 2)) {
        lua_getfield(L, 2, "data");
        if (lua_isstring(L, -1)) body = lua_tostring(L, -1);
        lua_pop(L, 1);

        lua_getfield(L, 2, "method");
        if (lua_isstring(L, -1)) method = lua_tostring(L, -1);
        lua_pop(L, 1);

        lua_getfield(L, 2, "timeout");
        if (lua_isnumber(L, -1)) {
            double t = lua_tonumber(L, -1);
            if (t >= 1.0 && t <= 60.0) timeout_ms = (int)(t * 1000.0);
        }
        lua_pop(L, 1);

        headers = dup_headers(L, 2);
    } else {
        headers = strdup("");
    }
    if (!method || !method[0]) {
        method = (body && body[0]) ? "POST" : "GET";
    }

    JNIEnv *env = NULL;
    const char *err = NULL;
    if (!ensure_jni_ready(&env, &err)) {
        free(headers);
        lua_pushinteger(L, 0);
        lua_pushstring(L, err ? err : "JNI error");
        return 2;
    }

    jstring jurl = (*env)->NewStringUTF(env, url);
    jstring jmethod = (*env)->NewStringUTF(env, method);
    jstring jhdrs = (*env)->NewStringUTF(env, headers ? headers : "");
    jstring jbody = (*env)->NewStringUTF(env, body ? body : "");
    free(headers);

    jobjectArray arr = (jobjectArray)(*env)->CallStaticObjectMethod(
        env, g_cls, g_mid, jurl, jmethod, jhdrs, jbody, (jint)timeout_ms
    );

    if (jurl) (*env)->DeleteLocalRef(env, jurl);
    if (jmethod) (*env)->DeleteLocalRef(env, jmethod);
    if (jhdrs) (*env)->DeleteLocalRef(env, jhdrs);
    if (jbody) (*env)->DeleteLocalRef(env, jbody);

    if ((*env)->ExceptionCheck(env) || !arr) {
        if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
        if (arr) (*env)->DeleteLocalRef(env, arr);
        lua_pushinteger(L, 0);
        lua_pushstring(L, "Native HTTPS call failed");
        return 2;
    }

    jstring jcode = (jstring)(*env)->GetObjectArrayElement(env, arr, 0);
    jstring jresp = (jstring)(*env)->GetObjectArrayElement(env, arr, 1);

    int code = 0;
    if (jcode) {
        const char *cstr = (*env)->GetStringUTFChars(env, jcode, NULL);
        if (cstr) {
            code = atoi(cstr);
            (*env)->ReleaseStringUTFChars(env, jcode, cstr);
        }
        (*env)->DeleteLocalRef(env, jcode);
    }

    lua_pushinteger(L, code);
    if (jresp) {
        const char *rstr = (*env)->GetStringUTFChars(env, jresp, NULL);
        if (rstr) {
            lua_pushstring(L, rstr);
            (*env)->ReleaseStringUTFChars(env, jresp, rstr);
        } else {
            lua_pushstring(L, "");
        }
        (*env)->DeleteLocalRef(env, jresp);
    } else {
        lua_pushstring(L, "");
    }

    (*env)->DeleteLocalRef(env, arr);
    return 2;
}

static const luaL_Reg https_funcs[] = {
    { "request", l_https_request },
    { NULL, NULL }
};

int luaopen_https(lua_State *L) {
    luaL_register(L, "https", https_funcs);
    return 1;
}
