#include <android/log.h>
#include <dlfcn.h>
#include <jni.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"

#define LOG_TAG "LongLastHttps"
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)
#define MAX_PAYLOAD_BYTES (4 * 1024 * 1024)
#define MAX_HEADERS_BYTES (64 * 1024)

typedef void *(*fn_get_env)(void);
typedef void *(*fn_get_act)(void);

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static fn_get_env p_get_env = NULL;
static fn_get_act p_get_act = NULL;
static jclass g_cls = NULL;
static jmethodID g_mid_bytes = NULL;

static int clear_exc(JNIEnv *env, const char *where) {
    if ((*env)->ExceptionCheck(env)) {
        LOGE("JNI exception at %s", where);
        (*env)->ExceptionClear(env);
        return 1;
    }
    return 0;
}

static int ensure_jni_ready(JNIEnv **out_env, const char **out_err) {
    pthread_mutex_lock(&g_lock);

    if (!p_get_env || !p_get_act) {
        p_get_env = (fn_get_env)dlsym(RTLD_DEFAULT, "SDL_AndroidGetJNIEnv");
        p_get_act = (fn_get_act)dlsym(RTLD_DEFAULT, "SDL_AndroidGetActivity");
    }
    if (!p_get_env || !p_get_act) {
        pthread_mutex_unlock(&g_lock);
        *out_err = "SDL Android JNI symbols unavailable";
        LOGE("%s", *out_err);
        return 0;
    }

    JNIEnv *env = (JNIEnv *)p_get_env();
    if (!env) {
        pthread_mutex_unlock(&g_lock);
        *out_err = "Could not obtain JNIEnv";
        LOGE("%s", *out_err);
        return 0;
    }

    if (!g_cls || !g_mid_bytes) {
        if ((*env)->PushLocalFrame(env, 16) != 0) {
            clear_exc(env, "PushLocalFrame(init)");
            pthread_mutex_unlock(&g_lock);
            *out_err = "JNI frame allocation failed";
            return 0;
        }
        jobject act = (jobject)p_get_act();
        jclass local_cls = NULL;
        jmethodID mid = NULL;
        if (act) {
            jclass act_cls = (*env)->GetObjectClass(env, act);
            jmethodID get_cl = act_cls ? (*env)->GetMethodID(env, act_cls, "getClassLoader", "()Ljava/lang/ClassLoader;") : NULL;
            if (!clear_exc(env, "getClassLoader.mid") && get_cl) {
                jobject cl = (*env)->CallObjectMethod(env, act, get_cl);
                if (!clear_exc(env, "getClassLoader") && cl) {
                    jclass cl_cls = (*env)->GetObjectClass(env, cl);
                    jmethodID load_cls = cl_cls ? (*env)->GetMethodID(env, cl_cls, "loadClass", "(Ljava/lang/String;)Ljava/lang/Class;") : NULL;
                    if (!clear_exc(env, "loadClass.mid") && load_cls) {
                        jstring cls_name = (*env)->NewStringUTF(env, "org.longlast.https.LongLastHttps");
                        if (!clear_exc(env, "NewStringUTF(cls)") && cls_name) {
                            local_cls = (jclass)(*env)->CallObjectMethod(env, cl, load_cls, cls_name);
                            if (clear_exc(env, "loadClass")) local_cls = NULL;
                        }
                    }
                }
            }
        }
        if (local_cls) {
            mid = (*env)->GetStaticMethodID(env, local_cls, "requestBytes", "([B[B[B[BI)[[B");
            if (clear_exc(env, "GetStaticMethodID(requestBytes)")) mid = NULL;
            if (mid) {
                jclass global_cls = (jclass)(*env)->NewGlobalRef(env, local_cls);
                if (!clear_exc(env, "NewGlobalRef") && global_cls) {
                    g_cls = global_cls;
                    g_mid_bytes = mid;
                }
            }
        }
        (*env)->PopLocalFrame(env, NULL);

        if (!g_cls || !g_mid_bytes) {
            pthread_mutex_unlock(&g_lock);
            *out_err = "LongLastHttps Java class not found";
            LOGE("%s", *out_err);
            return 0;
        }
    }

    pthread_mutex_unlock(&g_lock);
    *out_env = env;
    return 1;
}

static char *copy_lstr(lua_State *L, int idx, size_t *out_len) {
    size_t len = 0;
    const char *s = lua_tolstring(L, idx, &len);
    if (len > MAX_PAYLOAD_BYTES) {
        if (out_len) *out_len = 0;
        return NULL;
    }
    char *copy = (char *)malloc(len + 1);
    if (!copy) {
        if (out_len) *out_len = 0;
        return NULL;
    }
    if (s && len > 0) memcpy(copy, s, len);
    copy[len] = '\0';
    if (out_len) *out_len = len;
    return copy;
}

/* Pure C dynamic byte buffer: NEVER touches Lua stack during lua_next! */
static int buf_append(char **buf, size_t *len, size_t *cap, const char *data, size_t add_len) {
    if (*len + add_len + 1 > MAX_HEADERS_BYTES) return 0;
    if (*len + add_len + 1 > *cap) {
        size_t ncap = (*cap == 0) ? 256 : *cap;
        while (ncap < *len + add_len + 1) ncap *= 2;
        if (ncap > MAX_HEADERS_BYTES) ncap = MAX_HEADERS_BYTES;
        char *nb = (char *)realloc(*buf, ncap);
        if (!nb) return 0;
        *buf = nb;
        *cap = ncap;
    }
    if (add_len > 0) memcpy(*buf + *len, data, add_len);
    *len += add_len;
    (*buf)[*len] = '\0';
    return 1;
}

static int has_crlf(const char *s, size_t len) {
    for (size_t i = 0; i < len; i++) {
        if (s[i] == '\n' || s[i] == '\r' || s[i] == '\0') return 1;
    }
    return 0;
}

static char *dup_headers(lua_State *L, int opts_idx, size_t *out_len) {
    char *buf = (char *)malloc(256);
    size_t len = 0;
    size_t cap = buf ? 256 : 0;
    if (!buf) {
        if (out_len) *out_len = 0;
        return NULL;
    }
    buf[0] = '\0';

    if (lua_istable(L, opts_idx)) {
        lua_getfield(L, opts_idx, "headers");
        if (lua_istable(L, -1)) {
            int tbl = lua_gettop(L);
            lua_pushnil(L);
            while (lua_next(L, tbl) != 0) {
                if (lua_type(L, -2) == LUA_TSTRING && lua_type(L, -1) == LUA_TSTRING) {
                    size_t klen = 0, vlen = 0;
                    const char *k = lua_tolstring(L, -2, &klen);
                    const char *v = lua_tolstring(L, -1, &vlen);
                    if (k && v && klen > 0 && !has_crlf(k, klen) && !has_crlf(v, vlen)) {
                        if (!buf_append(&buf, &len, &cap, k, klen) ||
                            !buf_append(&buf, &len, &cap, ": ", 2) ||
                            !buf_append(&buf, &len, &cap, v, vlen) ||
                            !buf_append(&buf, &len, &cap, "\n", 1)) {
                            lua_pop(L, 2);
                            break;
                        }
                    }
                }
                lua_pop(L, 1); /* pop value, keep key for next lua_next */
            }
        }
        lua_pop(L, 1); /* pop headers table (or nil) */
    }
    if (out_len) *out_len = len;
    return buf;
}

static jbyteArray make_byte_array(JNIEnv *env, const char *data, size_t len) {
    jbyteArray arr = (*env)->NewByteArray(env, (jsize)len);
    if (!arr || clear_exc(env, "NewByteArray")) return NULL;
    if (data && len > 0) {
        (*env)->SetByteArrayRegion(env, arr, 0, (jsize)len, (const jbyte *)data);
        if (clear_exc(env, "SetByteArrayRegion")) return NULL;
    }
    return arr;
}

static int l_https_request(lua_State *L) {
    size_t url_len = 0, method_len = 0, body_len = 0, hdrs_len = 0;
    lua_checkstack(L, 8);
    luaL_checkstring(L, 1);
    char *url = copy_lstr(L, 1, &url_len);
    char *method = NULL;
    char *body = NULL;
    char *headers = NULL;
    int timeout_ms = 10000;

    if (!url) {
        lua_pushinteger(L, 0);
        lua_pushstring(L, "Out of memory or URL too large");
        return 2;
    }

    if (lua_istable(L, 2)) {
        lua_getfield(L, 2, "data");
        if (lua_type(L, -1) == LUA_TSTRING) {
            body = copy_lstr(L, -1, &body_len);
        }
        lua_pop(L, 1);

        lua_getfield(L, 2, "method");
        if (lua_type(L, -1) == LUA_TSTRING) {
            method = copy_lstr(L, -1, &method_len);
        }
        lua_pop(L, 1);

        lua_getfield(L, 2, "timeout");
        if (lua_isnumber(L, -1)) {
            double t = lua_tonumber(L, -1);
            if (t >= 1.0 && t <= 60.0) timeout_ms = (int)(t * 1000.0);
        }
        lua_pop(L, 1);

        headers = dup_headers(L, 2, &hdrs_len);
    }

    if (!body) {
        body = (char *)malloc(1);
        if (body) body[0] = '\0';
        body_len = 0;
    }
    if (!headers) {
        headers = (char *)malloc(1);
        if (headers) headers[0] = '\0';
        hdrs_len = 0;
    }
    if (!method || method_len == 0) {
        free(method);
        const char *def = (body_len > 0) ? "POST" : "GET";
        method_len = strlen(def);
        method = (char *)malloc(method_len + 1);
        if (method) memcpy(method, def, method_len + 1);
    }

    if (!method || !body || !headers) {
        free(url); free(method); free(body); free(headers);
        lua_pushinteger(L, 0);
        lua_pushstring(L, "Out of memory");
        return 2;
    }

    JNIEnv *env = NULL;
    const char *err = NULL;
    if (!ensure_jni_ready(&env, &err)) {
        free(url); free(method); free(body); free(headers);
        lua_pushinteger(L, 0);
        lua_pushstring(L, err ? err : "JNI error");
        return 2;
    }

    if ((*env)->PushLocalFrame(env, 16) != 0) {
        clear_exc(env, "PushLocalFrame(req)");
        free(url); free(method); free(body); free(headers);
        lua_pushinteger(L, 0);
        lua_pushstring(L, "JNI frame error");
        return 2;
    }

    jbyteArray jurl = make_byte_array(env, url, url_len);
    jbyteArray jmethod = make_byte_array(env, method, method_len);
    jbyteArray jhdrs = make_byte_array(env, headers, hdrs_len);
    jbyteArray jbody = make_byte_array(env, body, body_len);

    free(url);
    free(method);
    free(headers);
    free(body);

    if (!jurl || !jmethod || !jhdrs || !jbody) {
        (*env)->PopLocalFrame(env, NULL);
        lua_pushinteger(L, 0);
        lua_pushstring(L, "JNI buffer allocation failed");
        return 2;
    }

    jobjectArray arr = (jobjectArray)(*env)->CallStaticObjectMethod(
        env, g_cls, g_mid_bytes, jurl, jmethod, jhdrs, jbody, (jint)timeout_ms
    );

    if (clear_exc(env, "requestBytes") || !arr || (*env)->GetArrayLength(env, arr) < 2) {
        (*env)->PopLocalFrame(env, NULL);
        lua_pushinteger(L, 0);
        lua_pushstring(L, "Native HTTPS call failed");
        return 2;
    }

    int code = 0;
    jbyteArray jcode = (jbyteArray)(*env)->GetObjectArrayElement(env, arr, 0);
    if (!clear_exc(env, "get code") && jcode) {
        jsize clen = (*env)->GetArrayLength(env, jcode);
        if (clen > 0 && clen < 32) {
            char cbuf[32];
            (*env)->GetByteArrayRegion(env, jcode, 0, clen, (jbyte *)cbuf);
            if (!clear_exc(env, "read code")) {
                cbuf[clen] = '\0';
                code = atoi(cbuf);
            }
        }
    }

    lua_pushinteger(L, code);

    jbyteArray jresp = (jbyteArray)(*env)->GetObjectArrayElement(env, arr, 1);
    if (!clear_exc(env, "get resp") && jresp) {
        jsize rlen = (*env)->GetArrayLength(env, jresp);
        if (rlen > 0) {
            jbyte *rbytes = (*env)->GetByteArrayElements(env, jresp, NULL);
            if (rbytes) {
                lua_pushlstring(L, (const char *)rbytes, (size_t)rlen);
                (*env)->ReleaseByteArrayElements(env, jresp, rbytes, JNI_ABORT);
            } else {
                clear_exc(env, "GetByteArrayElements(resp)");
                lua_pushliteral(L, "");
            }
        } else {
            lua_pushliteral(L, "");
        }
    } else {
        lua_pushliteral(L, "");
    }

    (*env)->PopLocalFrame(env, NULL);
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
