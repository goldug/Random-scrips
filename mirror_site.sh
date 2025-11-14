#!/bin/bash
# mirror_site.sh – Advanced website mirroring tool using wget
# Features:
# - Dynamic real-time progress bar (no pv)
# - Resume support
# - Full vs update mode detection
# - Logging (main + wget log)
# - Offline test
# - Disk usage before/after
# - Summary report
#
# Usage: ./mirror_site.sh <URL>

if [ $# -lt 1 ]; then
    echo "Usage: $0 <URL>"
    exit 1
fi

URL="$1"
START_TS=$(date +%s)

# Extract domain
DOMAIN=$(echo "$URL" | sed -E 's~https?://~~; s~/.*~~')
OUTDIR="mirror_$DOMAIN"

LOGFILE="$OUTDIR/mirror.log"
WGETLOG="$OUTDIR/wget.log"

timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

#########################################
# Determine mode & prepare directory
#########################################

if [ -d "$OUTDIR" ]; then
    MODE="update"
else
    MODE="full"
    mkdir -p "$OUTDIR"
fi

#########################################
# Disk usage before
#########################################

DISK_BEFORE=$(du -sh "$OUTDIR" 2>/dev/null | awk '{print $1}')
[ -z "$DISK_BEFORE" ] && DISK_BEFORE="0"

echo "[$(timestamp)] ========== MIRROR STARTED ==========" | tee -a "$LOGFILE"
echo "[$(timestamp)] URL: $URL" | tee -a "$LOGFILE"
echo "[$(timestamp)] Mode: $MODE" | tee -a "$LOGFILE"
echo "[$(timestamp)] Output directory: $OUTDIR" | tee -a "$LOGFILE"
echo "[$(timestamp)] Disk usage before: $DISK_BEFORE" | tee -a "$LOGFILE"

echo "[$(timestamp)] Starting wget with dynamic progress bar..." | tee -a "$LOGFILE"
echo ""

#########################################
# Run wget with dynamic progress handling
#########################################

wget \
  --continue \
  --mirror \
  --timestamping \
  --convert-links \
  --adjust-extension \
  --page-requisites \
  --no-parent \
  --execute robots=off \
  --wait=1 \
  --limit-rate=1m \
  --restrict-file-names=windows \
  --directory-prefix="$OUTDIR" \
  "$URL" \
  2> >( 
        # Real-time dynamic progress monitor
        while IFS= read -r line; do
            if [[ "$line" =~ % ]]; then
                # Progress lines shown dynamically on one line
                printf "\r%s" "$line"
            else
                # All other output goes to wget.log
                echo "$line" >> "$WGETLOG"
            fi
        done
        echo  # ensure clean newline
     ) \
  >> "$WGETLOG"

RET=$?
echo ""

#########################################
# Disk usage after
#########################################

DISK_AFTER=$(du -sh "$OUTDIR" | awk '{print $1}')

#########################################
# File count
#########################################

FILECOUNT=$(find "$OUTDIR" -type f | wc -l)

#########################################
# Offline test
#########################################

OFFLINE_MAIN="$OUTDIR/$DOMAIN/index.html"
if [ -f "$OFFLINE_MAIN" ]; then
    OFFLINE_STATUS="OK – index.html found"
else
    OFFLINE_STATUS="FAILED – index.html missing"
fi

#########################################
# Runtime
#########################################

END_TS=$(date +%s)
RUNTIME=$((END_TS - START_TS))

#########################################
# Summary
#########################################

echo "[$(timestamp)]" | tee -a "$LOGFILE"
echo "[$(timestamp)] ========== SUMMARY ==========" | tee -a "$LOGFILE"

if [ $RET -eq 0 ]; then
    echo "[$(timestamp)] Wget status: SUCCESS" | tee -a "$LOGFILE"
else
    echo "[$(timestamp)] Wget status: ERRORS (exit code $RET)" | tee -a "$LOGFILE"
fi

echo "[$(timestamp)] Mode: $MODE" | tee -a "$LOGFILE"
echo "[$(timestamp)] Runtime: ${RUNTIME}s" | tee -a "$LOGFILE"
echo "[$(timestamp)] Files mirrored: $FILECOUNT" | tee -a "$LOGFILE"
echo "[$(timestamp)] Disk before: $DISK_BEFORE" | tee -a "$LOGFILE"
echo "[$(timestamp)] Disk after:  $DISK_AFTER" | tee -a "$LOGFILE"
echo "[$(timestamp)] Offline test: $OFFLINE_STATUS" | tee -a "$LOGFILE"
echo "[$(timestamp)] Local main page: $OFFLINE_MAIN" | tee -a "$LOGFILE"

echo "[$(timestamp)] ========== MIRROR COMPLETE ==========" | tee -a "$LOGFILE"
