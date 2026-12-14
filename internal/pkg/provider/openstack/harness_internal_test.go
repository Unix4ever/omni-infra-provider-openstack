// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/.

package openstack

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/gophercloud/gophercloud"
)

// newTestClient mirrors New(): one provider token, one endpoint per
// service, compute microversion 2.67. All service clients point at the
// same test server; Nova, Neutron and Glance paths are distinct.
func newTestClient(t *testing.T, handler http.Handler) *Client {
	t.Helper()

	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	providerClient := &gophercloud.ProviderClient{TokenID: "test-token"}

	base := &gophercloud.ServiceClient{
		ProviderClient: providerClient,
		Endpoint:       server.URL + "/",
	}

	compute := *base
	compute.Type = "compute" // set by NewServiceClient; drives the microversion header
	compute.Microversion = "2.67"

	return &Client{
		Cloud:   "test",
		image:   base,
		compute: &compute,
		network: base,
		volume:  base,
	}
}

// serverBody decodes a JSON request body into a generic map. It pins
// the exact wire contract of provider requests, including top-level
// keys such as scheduler_hints.
func serverBody(t *testing.T, r *http.Request) map[string]any {
	t.Helper()

	var body map[string]any

	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		t.Fatalf("decoding request body: %v", err)
	}

	return body
}

// writeJSON encodes v as the handler response, reporting encode failures.
func writeJSON(t *testing.T, w http.ResponseWriter, v any) {
	t.Helper()

	if err := json.NewEncoder(w).Encode(v); err != nil {
		t.Errorf("encoding response: %v", err)
	}
}

// writeBody writes a raw handler response, reporting write failures.
func writeBody(t *testing.T, w http.ResponseWriter, b []byte) {
	t.Helper()

	if _, err := w.Write(b); err != nil {
		t.Errorf("writing response: %v", err)
	}
}

// asMap asserts v is a JSON object. Handlers run off the test goroutine,
// so a mismatch is reported with Errorf and a nil map is returned.
func asMap(t *testing.T, v any) map[string]any {
	t.Helper()

	m, ok := v.(map[string]any)
	if !ok {
		t.Errorf("expected JSON object, got %T: %v", v, v)
	}

	return m
}

// asSlice asserts v is a JSON array.
func asSlice(t *testing.T, v any) []any {
	t.Helper()

	s, ok := v.([]any)
	if !ok {
		t.Errorf("expected JSON array, got %T: %v", v, v)
	}

	return s
}

// asString asserts v is a JSON string.
func asString(t *testing.T, v any) string {
	t.Helper()

	s, ok := v.(string)
	if !ok {
		t.Errorf("expected JSON string, got %T: %v", v, v)
	}

	return s
}
