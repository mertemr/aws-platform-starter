package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"testing"
)

func env(m map[string]string) func(string) string {
	return func(k string) string { return m[k] }
}

func TestLoadConfigDefaults(t *testing.T) {
	c := loadConfig(env(nil))
	if c.port != "8080" || c.environment != "unknown" || len(c.secretNames) != 0 {
		t.Fatalf("unexpected defaults: %+v", c)
	}
}

func TestLoadConfigSecretNames(t *testing.T) {
	c := loadConfig(env(map[string]string{"SECRET_ENV_NAMES": " B_TOKEN, A_PASSWORD ,,"}))
	if got := c.secretNames; len(got) != 2 || got[0] != "A_PASSWORD" || got[1] != "B_TOKEN" {
		t.Fatalf("secret names not trimmed and sorted: %v", got)
	}
}

func TestHealthz(t *testing.T) {
	h := newHandler(loadConfig(env(nil)), env(nil))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/healthz", nil))

	if rec.Code != http.StatusOK {
		t.Fatalf("status %d", rec.Code)
	}
	if cl := rec.Header().Get("Content-Length"); cl != strconv.Itoa(rec.Body.Len()) {
		t.Fatalf("Content-Length %q does not match body length %d", cl, rec.Body.Len())
	}
}

func TestInfoReportsSecretPresenceNotValues(t *testing.T) {
	vars := map[string]string{
		"APP_ENV":          "dev",
		"SECRET_ENV_NAMES": "API_TOKEN,MISSING",
		"API_TOKEN":        "s3cr3t",
	}
	h := newHandler(loadConfig(env(vars)), env(vars))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/", nil))

	if rec.Code != http.StatusOK {
		t.Fatalf("status %d", rec.Code)
	}
	if body := rec.Body.String(); contains(body, "s3cr3t") {
		t.Fatalf("secret value leaked: %s", body)
	}
	var got info
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatal(err)
	}
	if got.Environment != "dev" || !got.Secrets["API_TOKEN"] || got.Secrets["MISSING"] {
		t.Fatalf("unexpected info: %+v", got)
	}
}

func TestUnknownPathIs404(t *testing.T) {
	h := newHandler(loadConfig(env(nil)), env(nil))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/nope", nil))
	if rec.Code != http.StatusNotFound {
		t.Fatalf("status %d", rec.Code)
	}
}

func contains(s, sub string) bool {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return true
		}
	}
	return false
}
