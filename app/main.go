// Command app is the example service the platform deploys: a small HTTP API that reports
// its version and environment and whether its injected secrets arrived (never their values).
package main

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"sort"
	"strings"
	"syscall"
	"time"
)

// version is set at build time with -ldflags "-X main.version=...".
var version = "dev"

type config struct {
	port        string
	environment string
	secretNames []string
}

func loadConfig(getenv func(string) string) config {
	c := config{
		port:        getenv("PORT"),
		environment: getenv("APP_ENV"),
	}
	if c.port == "" {
		c.port = "8080"
	}
	if c.environment == "" {
		c.environment = "unknown"
	}
	for _, name := range strings.Split(getenv("SECRET_ENV_NAMES"), ",") {
		if name = strings.TrimSpace(name); name != "" {
			c.secretNames = append(c.secretNames, name)
		}
	}
	sort.Strings(c.secretNames)
	return c
}

type info struct {
	Service     string          `json:"service"`
	Version     string          `json:"version"`
	Environment string          `json:"environment"`
	Secrets     map[string]bool `json:"secrets_present"`
}

func newHandler(c config, getenv func(string) string) http.Handler {
	mux := http.NewServeMux()

	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})

	mux.HandleFunc("GET /{$}", func(w http.ResponseWriter, _ *http.Request) {
		present := make(map[string]bool, len(c.secretNames))
		for _, name := range c.secretNames {
			present[name] = getenv(name) != ""
		}
		writeJSON(w, http.StatusOK, info{
			Service:     "example-app",
			Version:     version,
			Environment: c.environment,
			Secrets:     present,
		})
	})

	return mux
}

// writeJSON always sends Content-Length: some proxies (and Floci's ALB) reject
// close-delimited bodies.
func writeJSON(w http.ResponseWriter, status int, v any) {
	body, err := json.Marshal(v)
	if err != nil {
		http.Error(w, "encoding error", http.StatusInternalServerError)
		return
	}
	body = append(body, '\n')
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Content-Length", itoa(len(body)))
	w.WriteHeader(status)
	_, _ = w.Write(body)
}

func itoa(n int) string {
	b, _ := json.Marshal(n)
	return string(b)
}

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	c := loadConfig(os.Getenv)

	srv := &http.Server{
		Addr:              ":" + c.port,
		Handler:           newHandler(c, os.Getenv),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      10 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	// ECS sends SIGTERM on deploys, scale-in and Spot interruption; drain, then exit.
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()

	go func() {
		logger.Info("listening", "port", c.port, "version", version, "environment", c.environment)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			logger.Error("server failed", "error", err)
			os.Exit(1)
		}
	}()

	<-ctx.Done()
	logger.Info("shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		logger.Error("shutdown failed", "error", err)
		os.Exit(1)
	}
}
