package org.longlast.https;

import androidx.annotation.Keep;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

@Keep
public final class LongLastHttps {
    private static final int MAX_RESPONSE_BYTES = 2 * 1024 * 1024;

    private LongLastHttps() {}

    @Keep
    public static byte[][] requestBytes(byte[] urlBytes, byte[] methodBytes, byte[] headersBytes, byte[] bodyBytes, int timeoutMs) {
        try {
            String urlStr = urlBytes != null ? new String(urlBytes, StandardCharsets.UTF_8) : "";
            String method = methodBytes != null ? new String(methodBytes, StandardCharsets.UTF_8) : "";
            String headersJoined = headersBytes != null ? new String(headersBytes, StandardCharsets.UTF_8) : "";
            String[] res = requestInternal(urlStr, method, headersJoined, bodyBytes, timeoutMs);
            return new byte[][] {
                (res[0] != null ? res[0] : "0").getBytes(StandardCharsets.UTF_8),
                (res[1] != null ? res[1] : "").getBytes(StandardCharsets.UTF_8)
            };
        } catch (Throwable e) {
            String msg = e.getClass().getSimpleName() + (e.getMessage() != null ? (": " + e.getMessage()) : "");
            return new byte[][] {
                "0".getBytes(StandardCharsets.UTF_8),
                msg.getBytes(StandardCharsets.UTF_8)
            };
        }
    }

    @Keep
    public static String[] request(String urlStr, String method, String headersJoined, String body, int timeoutMs) {
        byte[] bodyBytes = (body != null && !body.isEmpty()) ? body.getBytes(StandardCharsets.UTF_8) : null;
        return requestInternal(urlStr, method, headersJoined, bodyBytes, timeoutMs);
    }

    private static String[] requestInternal(String urlStr, String method, String headersJoined, byte[] bodyBytes, int timeoutMs) {
        HttpURLConnection conn = null;
        try {
            if (urlStr == null || !urlStr.startsWith("https://")) {
                return new String[] { "0", "Only https:// URLs are allowed" };
            }
            URL url = new URL(urlStr);
            conn = (HttpURLConnection) url.openConnection();
            String m = (method != null && !method.isEmpty()) ? method.toUpperCase() : "GET";
            conn.setRequestMethod(m);
            int to = Math.max(1000, Math.min(30000, timeoutMs > 0 ? timeoutMs : 10000));
            conn.setConnectTimeout(to);
            conn.setReadTimeout(to);
            conn.setInstanceFollowRedirects(true);
            conn.setUseCaches(false);

            if (headersJoined != null && !headersJoined.isEmpty()) {
                String[] lines = headersJoined.split("\n");
                for (String line : lines) {
                    int colon = line.indexOf(':');
                    if (colon > 0) {
                        String key = line.substring(0, colon).trim();
                        String val = line.substring(colon + 1).trim();
                        if (!key.isEmpty()) {
                            conn.setRequestProperty(key, val);
                        }
                    }
                }
            }

            if (bodyBytes != null && bodyBytes.length > 0 && ("POST".equals(m) || "PUT".equals(m) || "PATCH".equals(m))) {
                conn.setDoOutput(true);
                conn.setFixedLengthStreamingMode(bodyBytes.length);
                OutputStream os = conn.getOutputStream();
                try {
                    os.write(bodyBytes);
                    os.flush();
                } finally {
                    os.close();
                }
            }

            int code = conn.getResponseCode();
            InputStream is = (code >= 400) ? conn.getErrorStream() : conn.getInputStream();
            String responseText = "";
            if (is != null) {
                try {
                    ByteArrayOutputStream baos = new ByteArrayOutputStream();
                    byte[] buf = new byte[4096];
                    int n;
                    int total = 0;
                    while ((n = is.read(buf)) != -1) {
                        total += n;
                        if (total > MAX_RESPONSE_BYTES) break;
                        baos.write(buf, 0, n);
                    }
                    responseText = new String(baos.toByteArray(), StandardCharsets.UTF_8);
                } finally {
                    is.close();
                }
            }
            return new String[] { String.valueOf(code), responseText };
        } catch (Throwable e) {
            String msg = e.getClass().getSimpleName() + (e.getMessage() != null ? (": " + e.getMessage()) : "");
            return new String[] { "0", msg };
        } finally {
            if (conn != null) conn.disconnect();
        }
    }
}
