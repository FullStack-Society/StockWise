"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Trash2 } from "lucide-react";
import buttons from "@/styles/inventory/InventoryHeader.module.css";
import styles from "@/styles/inventory/InventoryActions.module.css";

export default function DestructiveConfirmationModal({
  title,
  description,
  confirmLabel = "Delete",
  requiredText,
  error,
  isPending,
  onCancel,
  onConfirm,
}: {
  title: string;
  description: string;
  confirmLabel?: string;
  requiredText?: string;
  error?: string;
  isPending: boolean;
  onCancel: () => void;
  onConfirm: () => void;
}) {
  const dialogRef = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const [confirmation, setConfirmation] = useState("");
  const confirmationRequired =
    requiredText !== undefined &&
    confirmation.trim().toLowerCase() !== requiredText.trim().toLowerCase();

  useEffect(() => {
    if (dialogRef.current && !dialogRef.current.open)
      dialogRef.current.showModal();
  }, []);

  return (
    <dialog
      ref={dialogRef}
      className={styles.modal}
      aria-labelledby={titleId}
      onClose={onCancel}
      onCancel={(event) => {
        if (isPending) event.preventDefault();
      }}
    >
      <div className={styles.modalBody}>
        <header className={styles.modalHeader}>
          <div>
            <h2 id={titleId} className={styles.modalTitle}>
              {title}
            </h2>
            <p className={styles.modalSubtitle}>{description}</p>
          </div>
        </header>
        {error && <p role="alert" className={styles.modalError}>{error}</p>}
        {requiredText !== undefined && (
          <label className={styles.field}>
            <span className={styles.label}>Type {requiredText} to confirm</span>
            <input
              className={styles.input}
              value={confirmation}
              onChange={(event) => setConfirmation(event.target.value)}
              autoComplete="off"
              autoFocus
            />
          </label>
        )}
        <footer className={styles.confirmActions}>
          <button
            type="button"
            onClick={() => dialogRef.current?.close()}
            disabled={isPending}
            className={buttons.button}
          >
            Cancel
          </button>
          <button
            type="button"
            onClick={onConfirm}
            disabled={isPending || confirmationRequired}
            className={styles.confirmDeleteButton}
          >
            <Trash2 size={14} aria-hidden />
            {isPending ? "Working…" : confirmLabel}
          </button>
        </footer>
      </div>
    </dialog>
  );
}
