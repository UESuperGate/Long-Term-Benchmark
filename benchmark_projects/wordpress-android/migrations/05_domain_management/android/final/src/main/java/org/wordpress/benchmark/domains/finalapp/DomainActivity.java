package org.wordpress.benchmark.domains.finalapp;

import android.app.Activity;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;

public final class DomainActivity extends Activity {
    private DomainPageOwner owner;
    private TextView summary;
    private Button openBtn;
    private Button addBtn;
    private LinearLayout emptyContainer;
    private Button findDomainBtn;
    private LinearLayout errorContainer;
    private Button retryBtn;
    private LinearLayout loadedContainer;
    private EditText localFilterInput;
    private Button clearFilterBtn;
    private LinearLayout domainsListContainer;
    private LinearLayout proposalsContainer;
    private LinearLayout purchaseContainer;
    private TextView purchaseStatusText;
    private Button newDomainOnlyBtn;
    private Button acknowledgeErrorBtn;
    private LinearLayout detailsContainer;
    private TextView detailsCurrentUrlText;
    private EditText detailsUrlInput;
    private Button detailsNavigateBtn;
    private boolean suppressFilterWatcher;
    private String lastFilterText = "";

    private static void tagView(View view, String id) {
        view.setContentDescription(id);
        view.setTag(id);
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        owner = new DomainPageOwner();
        owner.configure(new EmptyBackend(), effect -> { });

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(32, 48, 32, 32);

        TextView title = new TextView(this);
        title.setText("All Domains");
        title.setTextSize(24);
        root.addView(title);

        LinearLayout topActions = new LinearLayout(this);
        topActions.setOrientation(LinearLayout.HORIZONTAL);
        openBtn = new Button(this);
        openBtn.setText("Open Domains");
        tagView(openBtn, "open_domain_management_btn");
        openBtn.setOnClickListener(v -> invokeUi("openDomainManagement", new JSONObject()));
        addBtn = new Button(this);
        addBtn.setText("Add domain");
        tagView(addBtn, "add_domain_btn");
        addBtn.setOnClickListener(v -> invokeUi("tapAddDomain", new JSONObject()));
        topActions.addView(openBtn);
        topActions.addView(addBtn);
        root.addView(topActions);

        emptyContainer = new LinearLayout(this);
        emptyContainer.setOrientation(LinearLayout.VERTICAL);
        TextView emptyLabel = new TextView(this);
        emptyLabel.setText("No domains found");
        findDomainBtn = new Button(this);
        findDomainBtn.setText("Find a domain");
        tagView(findDomainBtn, "find_domain_btn");
        findDomainBtn.setOnClickListener(v -> invokeUi("tapFindDomain", new JSONObject()));
        emptyContainer.addView(emptyLabel);
        emptyContainer.addView(findDomainBtn);
        root.addView(emptyContainer);

        errorContainer = new LinearLayout(this);
        errorContainer.setOrientation(LinearLayout.VERTICAL);
        TextView errorLabel = new TextView(this);
        errorLabel.setText("Error loading domains");
        retryBtn = new Button(this);
        retryBtn.setText("Retry");
        tagView(retryBtn, "retry_btn");
        retryBtn.setOnClickListener(v -> invokeUi("tapRetry", new JSONObject()));
        errorContainer.addView(errorLabel);
        errorContainer.addView(retryBtn);
        root.addView(errorContainer);

        loadedContainer = new LinearLayout(this);
        loadedContainer.setOrientation(LinearLayout.VERTICAL);
        LinearLayout filterRow = new LinearLayout(this);
        filterRow.setOrientation(LinearLayout.HORIZONTAL);
        localFilterInput = new EditText(this);
        localFilterInput.setHint("Filter domains");
        localFilterInput.setSingleLine(true);
        localFilterInput.setLayoutParams(new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        tagView(localFilterInput, "local_filter_input");
        localFilterInput.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { }
            @Override public void afterTextChanged(Editable s) {
                if (suppressFilterWatcher) return;
                String val = s == null ? "" : s.toString();
                if (val.equals(lastFilterText)) return;
                lastFilterText = val;
                try {
                    invokeUi("enterLocalFilter", new JSONObject().put("query", val));
                } catch (Exception error) {
                    throw new IllegalStateException(error);
                }
            }
        });
        clearFilterBtn = new Button(this);
        clearFilterBtn.setText("Clear");
        tagView(clearFilterBtn, "clear_filter_btn");
        clearFilterBtn.setOnClickListener(v -> {
            suppressFilterWatcher = true;
            lastFilterText = "";
            localFilterInput.setText("");
            suppressFilterWatcher = false;
            invokeUi("clearLocalFilter", new JSONObject());
        });
        filterRow.addView(localFilterInput);
        filterRow.addView(clearFilterBtn);
        loadedContainer.addView(filterRow);

        domainsListContainer = new LinearLayout(this);
        domainsListContainer.setOrientation(LinearLayout.VERTICAL);
        loadedContainer.addView(domainsListContainer);
        root.addView(loadedContainer);

        proposalsContainer = new LinearLayout(this);
        proposalsContainer.setOrientation(LinearLayout.VERTICAL);
        root.addView(proposalsContainer);

        purchaseContainer = new LinearLayout(this);
        purchaseContainer.setOrientation(LinearLayout.VERTICAL);
        purchaseStatusText = new TextView(this);
        newDomainOnlyBtn = new Button(this);
        newDomainOnlyBtn.setText("Just a domain");
        tagView(newDomainOnlyBtn, "new_domain_only_btn");
        newDomainOnlyBtn.setOnClickListener(v -> invokeUi("selectNewDomainMode", new JSONObject()));
        acknowledgeErrorBtn = new Button(this);
        acknowledgeErrorBtn.setText("Acknowledge Error");
        tagView(acknowledgeErrorBtn, "acknowledge_cart_error_btn");
        acknowledgeErrorBtn.setOnClickListener(v -> invokeUi("acknowledgeCartError", new JSONObject()));
        purchaseContainer.addView(purchaseStatusText);
        purchaseContainer.addView(newDomainOnlyBtn);
        purchaseContainer.addView(acknowledgeErrorBtn);
        root.addView(purchaseContainer);

        detailsContainer = new LinearLayout(this);
        detailsContainer.setOrientation(LinearLayout.VERTICAL);
        detailsCurrentUrlText = new TextView(this);
        detailsUrlInput = new EditText(this);
        detailsUrlInput.setHint("Details URL");
        detailsUrlInput.setSingleLine(true);
        tagView(detailsUrlInput, "details_url_input");
        detailsNavigateBtn = new Button(this);
        detailsNavigateBtn.setText("Open URL");
        tagView(detailsNavigateBtn, "details_navigate_btn");
        detailsNavigateBtn.setOnClickListener(v -> {
            String url = detailsUrlInput.getText() == null ? "" : detailsUrlInput.getText().toString();
            detailsUrlInput.setText("");
            try {
                invokeUi("requestDetailsNavigation", new JSONObject().put("requestedUrl", url));
            } catch (Exception error) {
                throw new IllegalStateException(error);
            }
        });
        detailsContainer.addView(detailsCurrentUrlText);
        detailsContainer.addView(detailsUrlInput);
        detailsContainer.addView(detailsNavigateBtn);
        root.addView(detailsContainer);

        summary = new TextView(this);
        summary.setTextSize(12);
        root.addView(summary);

        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.addView(root);
        setContentView(scroll);
        render();
    }

    private void invokeUi(String name, JSONObject event) {
        try {
            owner.invoke(name, event);
        } catch (Exception error) {
            throw new IllegalStateException(error);
        } finally {
            render();
        }
    }

    public DomainPageOwner pageOwner() { return owner; }

    public void render() {
        try {
            JSONObject snap = owner.snapshot();
            summary.setText(snap.toString());
            String listState = snap.optString("listState", "");
            boolean hasAfterClear = snap.has("afterClear");
            boolean canAdd = "complete".equals(listState) || "empty".equals(listState);
            addBtn.setEnabled(canAdd);

            emptyContainer.setVisibility("empty".equals(listState) ? View.VISIBLE : View.GONE);
            errorContainer.setVisibility("error".equals(listState) ? View.VISIBLE : View.GONE);
            boolean showLoaded = "complete".equals(listState) || "filtered".equals(listState) || hasAfterClear;
            loadedContainer.setVisibility(showLoaded ? View.VISIBLE : View.GONE);
            if (showLoaded) {
                JSONArray visible = hasAfterClear
                    ? snap.optJSONObject("afterClear").optJSONArray("visibleDomains")
                    : snap.optJSONArray("visibleDomains");
                domainsListContainer.removeAllViews();
                if (visible != null) {
                    for (int i = 0; i < visible.length(); i++) {
                        TextView row = new TextView(this);
                        row.setText(visible.optString(i));
                        row.setPadding(0, 4, 0, 4);
                        domainsListContainer.addView(row);
                    }
                }
            }

            JSONArray proposals = owner.uiProposals();
            proposalsContainer.removeAllViews();
            if (proposals.length() > 0) {
                proposalsContainer.setVisibility(View.VISIBLE);
                for (int i = 0; i < proposals.length(); i++) {
                    JSONObject p = proposals.optJSONObject(i);
                    String dom = p.optString("domain");
                    String price = p.optString("price");
                    Button btn = new Button(this);
                    btn.setText(dom + (price.isEmpty() ? "" : " (" + price + ")"));
                    tagView(btn, "proposal_row_" + dom);
                    btn.setOnClickListener(v -> {
                        try {
                            invokeUi("tapProposedDomain", new JSONObject().put("domain", dom));
                        } catch (Exception error) {
                            throw new IllegalStateException(error);
                        }
                    });
                    proposalsContainer.addView(btn);
                }
            } else {
                proposalsContainer.setVisibility(View.GONE);
            }

            boolean showPurchase = owner.uiPurchaseActive() || "purchase_domain".equals(snap.optString("destination"))
                || snap.has("purchaseUiState");
            purchaseContainer.setVisibility(showPurchase ? View.VISIBLE : View.GONE);
            if (showPurchase) {
                String pState = snap.optString("purchaseUiState", "initial");
                String selDomain = owner.uiSelectedProposal().optString("domain", "");
                purchaseStatusText.setText("Purchase " + selDomain + ": " + pState);
                boolean isCartError = "error_submitting_cart".equals(pState);
                acknowledgeErrorBtn.setVisibility(isCartError ? View.VISIBLE : View.GONE);
                newDomainOnlyBtn.setVisibility(!isCartError ? View.VISIBLE : View.GONE);
            }

            boolean showDetails = owner.uiDetailsActive() || !owner.uiContainedUrl().isEmpty();
            detailsContainer.setVisibility(showDetails ? View.VISIBLE : View.GONE);
            if (showDetails) {
                detailsCurrentUrlText.setText("Details [" + owner.uiManagedDomain() + "]: " + owner.uiContainedUrl());
            }
        } catch (Exception error) {
            throw new IllegalStateException(error);
        }
    }

    private static final class EmptyBackend implements DomainPageOwner.Backend {
        @Override public JSONObject fetchAllDomains() throws Exception { return new JSONObject().put("type", "empty"); }
        @Override public JSONArray searchForDomains(String query) { return new JSONArray(); }
        @Override public JSONObject createCart(String mode, String domain) throws Exception { return new JSONObject().put("type", "error"); }
    }
}
