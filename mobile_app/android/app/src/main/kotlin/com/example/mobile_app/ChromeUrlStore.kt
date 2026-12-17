package com.example.mobile_app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object ChromeUrlStore {

    private const val PREFS = "chrome_url_history"
    private const val KEY_URLS = "captured_urls"
    private const val MAX_ITEMS = 100

    @Synchronized
    fun save(context: Context, url: String) {
        if (!url.startsWith("https://", true) &&
            !url.startsWith("http://", true)
        ) return

        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val oldData = prefs.getString(KEY_URLS, "[]") ?: "[]"
        val oldArray = JSONArray(oldData)

        val newArray = JSONArray()
        newArray.put(
            JSONObject()
                .put("url", url)
                .put("visited_at", System.currentTimeMillis())
        )

        for (i in 0 until oldArray.length()) {
            val item = oldArray.optJSONObject(i) ?: continue
            if (item.optString("url") == url) continue
            if (newArray.length() >= MAX_ITEMS) break
            newArray.put(item)
        }

        prefs.edit().putString(KEY_URLS, newArray.toString()).apply()
    }

    fun getAll(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val array = JSONArray(prefs.getString(KEY_URLS, "[]") ?: "[]")
        val result = mutableListOf<Map<String, Any>>()

        for (i in 0 until array.length()) {
            val item = array.optJSONObject(i) ?: continue
            result.add(
                mapOf(
                    "url" to item.optString("url"),
                    "visited_at" to item.optLong("visited_at")
                )
            )
        }

        return result
    }

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_URLS)
            .apply()
    }
}
