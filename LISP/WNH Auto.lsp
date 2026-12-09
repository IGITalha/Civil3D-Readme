;;;=============================================================================
;;; WNH Auto (WNHAUTO) - 2026-12-08
;;;
;;; Finds every well by itself, with no picking, and says exactly where it
;;; gets stuck. We run it on real jobs; each "STUCK" line tells us what the
;;; drawing would need (a polyline, a layer, a property) or what logic must
;;; change. Then we decide, fix, and run it again until every job passes.
;;;
;;; Needs Well Name Header.lsp loaded first (it uses its functions). It
;;; does not change Well Name Header.lsp or the WNH command.
;;;
;;; TRIAL LAYERS (2026-12-08, names not agreed yet - Investigation/README.md):
;;;   Drill Path - HZ           new horizontal drill paths, well centre -> BH
;;;   Drill Path - DD           new directional drill paths, well centre -> BH
;;;   Topo-BH-Symbols           one bottom hole symbol per new well (any
;;;                             block / state, or a POINT)
;;;   Topo-WC-Future            future well centres (skipped)
;;;   Topo-WH-Existing          existing wellheads (2026-12-09). Their names
;;;                             come from the AER data (A25), not the drawing.
;;; WNHLAYERS creates them (same look as Drill Path / Topo-WC-Symbols).
;;;
;;; What it reads (nothing is guessed):
;;;   Wells        every set of joined lines / polylines on a Drill Path - HZ
;;;                or - DD layer is one well. Well centre = the end where a
;;;                piece starts and no piece ends; bottom hole = where the
;;;                path ends. A bottom hole symbol there is ideal, not
;;;                required; one NEAR the end but not on it stops it.
;;;   Vertical     no path, and a well centre symbol (filled, Topo-WC-Symbols)
;;;                and/or a bottom hole symbol on that spot
;;;   Type         the path's layer (HZ / DD); vertical = none
;;;   Operator     the "Operator" drawing property
;;;   Existing     every wellhead on Topo-WH-Existing. Its name is the AER
;;;                one, from the data JOBINFO brings in (object data):
;;;                surface_hole point on the wellhead -> licence number ->
;;;                bottom_hole point with that licence -> well_name, well_uwi.
;;;                AER name says HZ / DD but no well_bore line with that
;;;                licence: written without the HZ / DD (vertical), with a
;;;                note (A25, 25420). Listed for clients that list them
;;;                (Tourmaline); always counted for 100/102.
;;;                Nothing on that layer: the old way - AER survey lines that
;;;                start on the pad, type from the "HZ or DD" property.
;;;   Order        the order the paths were drawn in (no rule agreed yet)
;;;   Surface LS   from each well centre; listed per surface location and
;;;                compared with page 1's "LS .. Sec .. Twp .. Rge .." line(s)
;;;   LS-SEC-TWP   the ats_lsd polygon each point is inside (official ATS grid,
;;;   -RGE-MER     brought in by JOBINFO); outside them: WNH's section labels
;;;   The rest (UWI, strike area) is the same as WNH.
;;;
;;; It shows the names next to what page 1 says now, so a finished job is a
;;; test: every name should say "same as page 1".
;;; Page 1 is changed only if nothing is stuck and you answer Yes.
;;; One U undoes it.
;;;=============================================================================

(setq WNHA_PATH_LAYERS '(("Drill Path - HZ" . "HZ") ("Drill Path - DD" . "DD")))
(setq WNHA_OLD_PATH_LAYER "Drill Path")
(setq WNHA_BH_LAYER "Topo-BH-Symbols")
(setq WNHA_FUTURE_LAYER "Topo-WC-Future")
(setq WNHA_EXIST_LAYER "Topo-WH-Existing")
;;; AER well data brought in by JOBINFO: object data tables (= database tables)
(setq WNHA_SH_TABLE "surface_hole")
(setq WNHA_BH_TABLE "bottom_hole")
(setq WNHA_WB_TABLE "well_bore")
(setq WNHA_SH_TOL 5.0)				; a surface_hole point within this (m) of a wellhead is that well (trial value)
(setq WNHA_TOL 0.5)				; a symbol counts as "on" a point within this (m)
;;; Official ATS LSD polygons (JOBINFO brings in the ats_lsd data set): layer
;;; and object data table, each polygon with lsd / sec / twp / rge / mer
(setq WNHA_ATS_LAYER "ats_lsd")
(setq WNHA_ATS_TABLE "ats_lsd")

(defun c:WNHAUTO (/ *error* res wells stuck notes rpt ss ans)
  (defun *error* (msg)
    (wnha-use-ats nil)
    (if (not (wcmatch (strcase msg) "*CANCEL*,*QUIT*,*EXIT*"))
      (princ (strcat "\nWNHAUTO error: " msg)))
    (command-s "_.UNDO" "_END")
    (princ))
  (if (not (and (boundp 'wnh-get-wells) wnh-get-wells))
    (progn (alert "Load Well Name Header.lsp first (WNHAUTO uses it).") (exit)))
  (setvar "CMDECHO" 0)
  (setq *wnh-strike-file* nil *wnh-page1* nil *wnh-split-pick* nil)

  (wnha-use-ats T)				; LS from the ATS polygons while finding the wells
  (setq res (wnha-run))
  (wnha-use-ats nil)
  (setq wells (car res)
        stuck (cadr res)
        notes (caddr res)
        rpt   (wnha-report wells stuck notes))
  (princ (strcat "\n" rpt))
  (textscr)
  (alert (if (> (strlen rpt) 1800) (strcat (substr rpt 1 1800) "\n...\n(full report on the command line, F2)") rpt))

  (if (and wells (null stuck))
    (progn
      (initget "Yes No")
      (setq ans (getkword "\nWrite these names to page 1? [Yes/No] <No>: "))
      (if (and (= ans "Yes") (setq ss (wnh-find-name-lines)))
        (progn
          (if (/= (getvar "CTAB") (car ss)) (setvar "CTAB" (car ss)))
          (command "_.UNDO" "_BEGIN")
          (wnh-write wells (cdr ss))
          (wnh-update-props wells)
          (command "_.UNDO" "_END")
          (princ (strcat "\nWNHAUTO: wrote " (itoa (length wells)) " well name line(s).")))
        (princ "\nPage 1 not changed.")))
    (princ "\nWNHAUTO is stuck (see the list) - page 1 not changed."))
  (princ))

;;; Create the trial layers that are missing. Never changes a layer that
;;; already exists.
(defun c:WNHLAYERS (/ made)
  (foreach x (list (list "Drill Path - HZ" "Drill Path")
                   (list "Drill Path - DD" "Drill Path")
                   (list WNHA_BH_LAYER "Topo-WC-Symbols")
                   (list WNHA_FUTURE_LAYER "Topo-WC-Symbols")
                   (list WNHA_EXIST_LAYER "Topo-WC-Symbols"))
    (if (wnha-make-layer (car x) (cadr x)) (setq made (cons (car x) made))))
  (princ (if made
           (strcat "\nCreated: " (wnha-commas (reverse made)))
           "\nAll trial layers already exist."))
  (princ))

;;; Move well centre symbols to the future layer by typing (or clicking) the
;;; point WNHAUTO printed. For symbols too small or too hidden to click.
(defun c:WCFUTURE (/ p ss i e q n)
  (wnha-make-layer WNHA_FUTURE_LAYER "Topo-WC-Symbols")
  (setq n 0)
  (while (setq p (getpoint "\nType the future well centre X,Y (from WNHAUTO) <Enter = done>: "))
    (setq p (trans p 1 0))
    (if (setq ss (ssget "_X" (list '(0 . "INSERT") (cons 8 WNH_WC_LAYER) '(410 . "Model"))))
      (repeat (setq i (sslength ss))
        (setq e (entget (ssname ss (setq i (1- i)))) q (cdr (assoc 10 e)))
        (if (< (distance (list (car p) (cadr p)) (list (car q) (cadr q))) 0.5)
          (progn (entmod (subst (cons 8 WNHA_FUTURE_LAYER) (assoc 8 e) e))
                 (setq n (1+ n))
                 (princ "  moved."))))))
  (princ (strcat "\nMoved " (itoa n) " symbol(s) to " WNHA_FUTURE_LAYER "."))
  (princ))

;;; New layer with the colour / linetype / lineweight of base (if base exists)
(defun wnha-make-layer (name base / b)
  (if (not (tblsearch "LAYER" name))
    (progn
      (if (tblobjname "LAYER" base) (setq b (entget (tblobjname "LAYER" base))))
      (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord")
                     (cons 2 name) '(70 . 0)
                     (cons 62 (if b (abs (cdr (assoc 62 b))) 7))
                     (cons 6 (if b (cdr (assoc 6 b)) "Continuous"))
                     (cons 370 (if (and b (assoc 370 b)) (cdr (assoc 370 b)) -3)))))))


;;; ---- The run ----------------------------------------------------------------
;;; Returns (wells stuck notes). stuck = things that stop it; notes = things
;;; to look at that don't stop it. wells are shown even when it's stuck.
(defun wnha-run (/ secs found news olds exs stuck notes op typ aer wells)
  (setq secs  (wnh-section-labels)
        found (wnha-find-wells)
        news  (car found)
        stuck (cadr found)
        notes (caddr found)
        olds  (cadddr found)
        exs   olds
        op    (wnh-prop "Operator"))
  (if (null secs)
    (setq stuck (append stuck (list (strcat "No section labels (MTEXT on layer \"" WNH_SECTION_LAYER
                                            "\" in Model). Needed for every LS-SEC-TWP-RGE.")))))
  (if (or (= op "") (= (strcase op) "OPERATOR"))
    (setq stuck (append stuck (list "Operator drawing property is empty or still the placeholder."))))
  (if (null news)
    (setq stuck (append stuck (list "No wells found (see the lines above)."))))
  (if (and news secs)
    (progn
      (setq aer (wnh-existing-wells (mapcar (function (lambda (n) (list (car n) (cadr n)))) news) secs))
      (cond
        ;; existing wellheads on their own layer
        (olds
         (setq found (wnha-existing-aer olds)
               olds  (car found)
               stuck (append stuck (cadr found))
               notes (append notes (caddr found)))
         (setq notes (append notes (list (strcat (itoa (length exs)) " wellhead(s) on \"" WNHA_EXIST_LAYER "\", "
                                                 (itoa (length olds)) " named from the AER data"
                                                 (if (wnh-client-opt op 2)
                                                   ", all listed. Page 1 may list fewer."
                                                   ", counted for 100/102 only (this client doesn't list them).")))))
         ;; AER survey lines on the pad with no wellhead there
         (foreach r aer
           (if (not (wnh-nearest-within (nth 11 r) exs 10.0))
             (setq notes (append notes (list (strcat "AER survey line starts on the pad at " (wnha-pt (nth 11 r))
                                                     ", but there's no wellhead on \"" WNHA_EXIST_LAYER
                                                     "\" there: not counted. If it's an existing well, put its wellhead on that layer.")))))))
        ;; the old way: AER survey lines, type from the drawing property
        ((and aer (wnh-client-opt op 2))
         (setq notes (append notes (list (strcat "Listed all " (itoa (length aer))
                                                 " existing wells on the pad (AER survey lines; vertical ones have none)."
                                                 " Page 1 may list fewer. Put existing wellheads on \"" WNHA_EXIST_LAYER
                                                 "\" to find them all, each with its own type."))))
         (setq typ (strcase (wnh-prop "HZ or DD")))
         (if (not (member typ '("HZ" "DD")))
           (setq stuck (append stuck (list (strcat "Existing wells to list, but their type is unknown: the \"HZ or DD\""
                                                   " property is \"" typ "\". Put them on \"" WNHA_EXIST_LAYER "\"."))))))
        )
      (setq wells (wnha-get-wells news olds typ secs op (and exs T)))
      (setq notes (append notes (list "Order: the order the paths were drawn in. No order rule agreed yet.")))))
  ;; Where the LS-SEC-TWP-RGE came from
  (setq notes
    (append notes
      (list (cond ((null *wnha-ats*)
                   (strcat "LS from the section labels: no ATS LSD polygons (layer \"" WNHA_ATS_LAYER
                           "\"). Can be wrong near a section / range line - bring ats_lsd in with JOBINFO."))
                  ((= *wnha-hits* 0)
                   (strcat "ats_lsd polygons found (" (itoa (length *wnha-ats*)) "), but no point was looked up in them"
                           " (outside them, or the swap didn't take). LS from the section labels."))
                  (*wnha-nolsd*
                   (strcat "LS from the ATS LSD polygons, except " (itoa (length *wnha-nolsd*))
                           " point(s) outside them (section labels used): " (wnha-pts (reverse *wnha-nolsd*))
                           ". Bring ats_lsd in over a bigger area to cover them."))
                  (T "LS from the ATS LSD polygons (ats_lsd) for every point.")))))
  (list wells stuck notes))


;;; ---- Finding the wells --------------------------------------------------------
;;; Returns (news stuck notes); news = ((wellCentre bottomHole hasPath type) ...)
;;; and olds = existing wellhead points on WNHA_EXIST_LAYER
(defun wnha-find-wells (/ typed pieces old syms bhs futs exs usedbh news olds stuck notes
                          starts ends typs bh near s ex)
  (foreach lt WNHA_PATH_LAYERS
    (foreach v (wnha-pieces (car lt)) (setq typed (cons (cons v (cdr lt)) typed))))
  (setq typed  (reverse typed)
        pieces (mapcar 'car typed)
        old    (wnha-pieces WNHA_OLD_PATH_LAYER)
        syms   (wnh-wc-symbols)
        bhs    (wnha-points WNHA_BH_LAYER)
        futs   (wnha-points WNHA_FUTURE_LAYER)
        exs    (wnha-points WNHA_EXIST_LAYER))
  (if old
    (setq stuck (append stuck (list (strcat (itoa (length old)) " drill path piece(s) still on layer \"" WNHA_OLD_PATH_LAYER
                                            "\". Move each to \"Drill Path - HZ\" or \"Drill Path - DD\".")))))

  ;; Wells with a drill path
  (foreach comp (wnha-components pieces)
    (setq starts (wnha-starts comp) typs nil)
    (foreach q comp
      (if (not (member (cdr (assoc q typed)) typs)) (setq typs (cons (cdr (assoc q typed)) typs))))
    (cond
      ((null starts)
       (setq stuck (append stuck (list (strcat "Drill path near " (wnha-pt (car (car comp)))
                                               ": it's a loop, no end is clearly the well centre.")))))
      ((cdr starts)
       (setq stuck (append stuck (list (strcat "Drill path near " (wnha-pt (car (car comp))) ": "
                                               (itoa (length starts)) " ends could be the well centre ("
                                               (wnha-pts starts) "). Pieces drawn in different directions?")))))
      ((cdr typs)
       (setq stuck (append stuck (list (strcat "Drill path from well centre " (wnha-pt (car starts))
                                               " is partly on the HZ layer and partly on the DD layer.")))))
      (T
       (setq ends (wnha-ends (car starts) comp))
       (cond
         ((cdr ends)
          (setq stuck (append stuck (list (strcat "Drill path from well centre " (wnha-pt (car starts))
                                                  " splits into " (itoa (length ends)) " bottom holes ("
                                                  (wnha-pts ends) ").")))))
         ;; a bottom hole symbol near the end but not on it: they disagree
         ((and (null (setq bh (wnh-nearest-within (car ends) bhs WNHA_TOL)))
               (setq near (wnh-nearest-within (car ends) bhs 5.0)))
          (setq usedbh (cons near usedbh)
                stuck  (append stuck (list (strcat "Drill path from well centre " (wnha-pt (car starts)) " ends at "
                                                   (wnha-pt (car ends)) ", but the bottom hole symbol is "
                                                   (rtos (distance near (car ends)) 2 2) " m away (" (wnha-pt near)
                                                   "). Which one is the bottom hole?")))))
         (T
          ;; bottom hole = the path's end; a symbol there is ideal, not required.
          ;; A path from an existing wellhead isn't a new well (its name comes
          ;; from the AER data).
          (setq ex (wnh-nearest-within (car starts) exs 1.0))
          (if ex
            (setq notes (append notes (list (strcat "Path from existing wellhead " (wnha-pt (car starts))
                                                    " ignored (existing wells come from the AER data)."))))
            (setq news (append news (list (list (car starts) (car ends) T (car typs))))))
          (if (or bh ex)
            (if bh (setq usedbh (cons bh usedbh)))
            (setq notes (append notes (list (strcat "Well centre " (wnha-pt (car starts))
                                                    ": no bottom hole symbol at the path's end ("
                                                    (wnha-pt (car ends)) "); used the path's end. Ideally put one on \""
                                                    WNHA_BH_LAYER "\".")))))
          (setq s (wnha-sym-at (car starts) syms))
          (if (and (null s) (null ex))
            (setq notes (append notes (list (strcat "Well centre " (wnha-pt (car starts))
                                                    " has no well symbol on Topo-WC-Symbols.")))))
          (if (cdr comp)
            (setq notes (append notes (list (strcat "Well centre " (wnha-pt (car starts)) ": path drawn in "
                                                    (itoa (length comp)) " pieces (one polyline per well is the standard).")))))))))
    )

  ;; A bottom hole symbol on an existing wellhead isn't a new vertical well
  (foreach e exs
    (if (setq bh (wnh-nearest-within e bhs WNHA_TOL)) (setq usedbh (cons bh usedbh))))
  (setq olds exs)

  ;; Vertical wells (no path): a well centre symbol and a bottom hole symbol
  ;; on the same spot, or just one of them (Talha, 2026-12-08).
  ;; A lone well centre symbol counts only in the filled "new well centre"
  ;; look, so existing wellheads ("Found WH") aren't read as new wells.
  (foreach s syms
    (if (and (not (wcmatch (strcase (cadr s)) "HEEL*"))
             (not (vl-some (function (lambda (q) (or (< (distance (car s) (car q)) 1.0)
                                                     (< (distance (car s) (last q)) 1.0))))
                           pieces))
             (not (vl-some (function (lambda (n) (< (distance (car s) (car n)) WNHA_TOL))) news))
             (not (wnh-nearest-within (car s) exs 1.0)))
      (cond
        ((setq bh (wnh-nearest-within (car s) bhs WNHA_TOL))
         (setq news   (append news (list (list (car s) (car s) nil "")))
               usedbh (cons bh usedbh)
               notes  (append notes (list (strcat "Vertical well at " (wnha-pt (car s))
                                                  " (well centre + bottom hole symbol, no path).")))))
        ((wcmatch (strcase (cadr s)) "PLACED WC WITH FILL*")
         (setq news  (append news (list (list (car s) (car s) nil "")))
               notes (append notes (list (strcat "Vertical well at " (wnha-pt (car s))
                                                 " (well centre symbol, no path). If it isn't vertical: future -> \""
                                                 WNHA_FUTURE_LAYER "\"; otherwise draw its path."))))))))

  ;; Bottom hole symbols on their own (no path, no well centre): vertical
  (foreach b bhs
    (if (not (vl-some (function (lambda (u) (equal u b 1e-6))) usedbh))
      (setq news  (append news (list (list b b nil "")))
            notes (append notes (list (strcat "Vertical well at " (wnha-pt b)
                                              " (bottom hole symbol only, no path, no well centre symbol)."))))))
  (if futs
    (setq notes (append notes (list (strcat (itoa (length futs)) " future well centre(s) on \"" WNHA_FUTURE_LAYER "\" skipped.")))))
  (list news stuck notes olds))

;;; Path pieces on one layer: one vertex list (2D) per LINE / LWPOLYLINE
(defun wnha-pieces (lay / ss i v lst)
  (if (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE,LINE") (cons 8 lay) '(410 . "Model"))))
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq v (wnh-ent-verts (entget (ssname ss i))) i (1+ i))
        (if (and (cdr v) (> (distance (car v) (last v)) WNH_JOIN_TOL))
          (setq lst (cons v lst))))))
  (reverse lst))

;;; Insertion points of blocks / points on one layer (Model)
(defun wnha-points (lay / ss i lst)
  (if (setq ss (ssget "_X" (list '(0 . "INSERT,POINT") (cons 8 lay) '(410 . "Model"))))
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq lst (cons (wnh-2d (wnh-dxf 10 (entget (ssname ss i)))) lst) i (1+ i)))))
  lst)

;;; Joined groups of path pieces
(defun wnha-components (pieces / left comp out)
  (setq left pieces)
  (while left
    (setq comp (wnh-component (car left) left)
          out  (cons comp out)
          left (vl-remove-if (function (lambda (p) (member p comp))) left)))
  (reverse out))

;;; Ends where a piece starts and no piece ends
(defun wnha-starts (comp / ends)
  (foreach q comp
    (foreach a (list (car q) (last q))
      (if (not (vl-some (function (lambda (b) (< (distance a b) WNH_JOIN_TOL))) ends))
        (setq ends (cons a ends)))))
  (vl-remove-if-not
    (function (lambda (a) (and (vl-some (function (lambda (q) (< (distance a (car q)) WNH_JOIN_TOL))) comp)
                               (not (vl-some (function (lambda (q) (< (distance a (last q)) WNH_JOIN_TOL))) comp)))))
    ends))

;;; Distinct places the path from wc can end (copies end in the same place)
(defun wnha-ends (wc comp / dist)
  (foreach x (wnh-walk wc nil comp)
    (if (not (vl-some (function (lambda (d) (< (distance d (car x)) 1.0))) dist))
      (setq dist (append dist (list (car x))))))
  dist)

;;; Visibility state of the well symbol at p, or nil
(defun wnha-sym-at (p syms)
  (vl-some (function (lambda (s) (if (< (distance p (car s)) 1.0) (cadr s)))) syms))


;;; ---- Existing wells from the AER data (A25) ---------------------------------
;;; exs = wellhead points. Returns (olds stuck notes), olds =
;;; ((wellhead bottomHole hasPath type name uwi) ...).
(defun wnha-existing-aer (exs / tabs shs bhs wbs stuck notes olds near lic rows row name typ path uwi)
  (setq tabs (wnha-od-tables))
  (foreach t1 (list WNHA_SH_TABLE WNHA_BH_TABLE WNHA_WB_TABLE)
    (if (not (member (strcase t1) tabs))
      (setq stuck (append stuck (list (strcat "No \"" t1 "\" object data in the drawing. Bring the AER wells in with JOBINFO"
                                              " (surface_hole, bottom_hole, well_bore) to name the existing wells."))))))
  (if (null stuck)
    (progn
      (setq shs (wnha-od-ents "POINT" WNHA_SH_TABLE '("well_licence_number"))
            bhs (wnha-od-ents "POINT" WNHA_BH_TABLE '("well_licence_number" "well_name" "well_uwi"))
            wbs (mapcar 'cadr (wnha-od-ents "LWPOLYLINE,POLYLINE" WNHA_WB_TABLE '("well_licence_number"))))
      (setq notes (append notes (list (strcat "AER data read: " (itoa (length shs)) " surface hole(s) " (wnha-licences shs) ", "
                                              (itoa (length bhs)) " bottom hole(s) " (wnha-licences bhs) ", "
                                              (itoa (length wbs)) " well_bore line(s) (licences " (wnha-commas wbs) ")."))))
      (foreach e exs
        (setq near (vl-sort (vl-remove-if-not (function (lambda (x) (<= (distance e (car x)) WNHA_SH_TOL))) shs)
                            (function (lambda (a b) (< (distance e (car a)) (distance e (car b))))))
              lic  (cadr (car near)))
        (cond
          ((null near)
           (setq stuck (append stuck (list (strcat "Existing wellhead at " (wnha-pt e) ": no AER surface hole (surface_hole data) within "
                                                   (rtos WNHA_SH_TOL 2 0) " m. "
                                                   (if shs
                                                     (strcat "Nearest: licence " (cadr (wnha-nearest-row e shs)) ", "
                                                             (rtos (distance e (car (wnha-nearest-row e shs))) 2 2) " m away at "
                                                             (wnha-pt (car (wnha-nearest-row e shs))) ".")
                                                     "None could be read (0 points with surface_hole object data).")))))))
          ((vl-some (function (lambda (x) (/= (cadr x) lic))) (cdr near))
           (setq stuck (append stuck (list (strcat "Existing wellhead at " (wnha-pt e) ": more than one AER surface hole within "
                                                   (rtos WNHA_SH_TOL 2 0) " m (licences "
                                                   (wnha-commas (mapcar 'cadr near)) "). Which well is it?")))))
          ((null (setq rows (vl-remove-if-not (function (lambda (x) (= (cadr x) lic))) bhs)))
           (setq stuck (append stuck (list (strcat "Existing wellhead at " (wnha-pt e) " (licence " lic
                                                   "): no AER bottom hole with that licence in the drawing. Bring bottom_hole in over a bigger area.")))))
          (T
           ;; one bottom hole per leg; the first event (/0) gives the name
           (setq row  (cond ((vl-some (function (lambda (x) (if (wcmatch (nth 3 x) "*/0") x))) rows)) ((car rows)))
                 name (vl-string-trim " " (caddr row))
                 typ  (cond ((member "HZ" (wnh-split name " ")) "HZ") ((member "DD" (wnh-split name " ")) "DD") (T ""))
                 path (member lic wbs)
                 uwi  (strcat "1" (substr (nth 3 row) 1 2)))
           (if (vl-some (function (lambda (x) (/= (vl-string-trim " " (caddr x)) name))) rows)
             (setq notes (append notes (list (strcat "Licence " lic ": the AER legs have different names; used " name " (" (nth 3 row) ")")))))
           (if (and (/= typ "") (not path))
             (setq notes (append notes (list (strcat "AER name " name " says " typ ", but there's no well_bore line for licence " lic
                                                     ": written as vertical (A25).")))
                   name  (wnha-drop-word name typ)
                   typ   ""))
           (setq notes (append notes (list (strcat "Existing wellhead " (wnha-pt e) " = licence " lic " (AER surface hole "
                                                   (rtos (distance e (car (car near))) 2 2) " m away).")))
                 olds  (append olds (list (list e (car row) (if path T nil) typ name uwi)))))))))
  (list olds stuck notes))

;;; Row nearest to p
(defun wnha-nearest-row (p rows)
  (car (vl-sort rows (function (lambda (a b) (< (distance p (car a)) (distance p (car b))))))))

;;; "(licences 472309, 460913)"
(defun wnha-licences (rows / l)
  (foreach r rows (if (not (member (cadr r) l)) (setq l (append l (list (cadr r))))))
  (strcat "(licences " (wnha-commas l) ")"))

;;; Upper-case names of the object data tables in the drawing
(defun wnha-od-tables (/ l)
  (if (and (boundp 'ade_odtablelist) ade_odtablelist)
    (progn (setq l (vl-catch-all-apply 'ade_odtablelist nil))
           (if (vl-catch-all-error-p l) nil (mapcar 'strcase l)))))

;;; ((point field1 field2 ...) ...) for each Model object of type etype with
;;; a record in the object data table. Text fields as text; licence numbers
;;; without leading zeros so "0472309" and 472309 match.
(defun wnha-od-ents (etype table fields / ss i en f out)
  (if (setq ss (ssget "_X" (list (cons 0 etype) '(410 . "Model"))))
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i)
              i  (1+ i)
              f  (mapcar (function (lambda (c) (vl-catch-all-apply 'ade_odgetfield (list en table c 0)))) fields))
        (if (not (vl-some (function (lambda (x) (or (null x) (vl-catch-all-error-p x)))) f))
          (setq out (cons (cons (wnh-2d (wnh-dxf 10 (entget en)))
                                (mapcar (function (lambda (x c) (wnha-od-str x (= c "well_licence_number")))) f fields))
                          out))))))
  out)

(defun wnha-od-str (x lic)
  (setq x (if (numberp x) (rtos x 2 0) x))
  (if lic (itoa (atoi x)) x))

;;; name without one word ("TOURMALINE HZ SMOKY 8-1-57-2" - "HZ")
(defun wnha-drop-word (name word)
  (wnha-join (vl-remove word (wnh-split name " "))))
(defun wnha-join (lst / s)
  (setq s "")
  (foreach x lst (setq s (strcat s (if (= s "") "" " ") x)))
  s)


;;; ---- Names --------------------------------------------------------------------
;;; Like WNH's wnh-get-wells, but each existing well has its own type.
;;; news = ((wellCentre bottomHole hasPath type) ...); olds = the same plus
;;; (name uwi) from the AER data, and the AER name is used as it is. With no
;;; wellheads on the layer (onlayer nil), existing wells come from the AER
;;; survey lines (WNH's way), type typ.
;;; New and existing wells go through wnh-wells-from-paths together, so each
;;; "Bottom Hole 102/.." label goes to one well.
(defun wnha-get-wells (news olds typ secs op onlayer / strike smap recs r k all bhs tr sl uwi loc out)
  (setq strike       (car (wnh-check-strike (wnh-prop "Strike Area")))
        *wnh-header* (wnh-header-texts)
        smap         (wnh-header-strikes *wnh-header*)
        recs         (wnh-wells-from-paths (mapcar (function (lambda (w) (list (car w) (cadr w)))) (append news olds)) secs)
        k            0)
  ;; record + (type order hasPath), as in wnh-get-wells
  (foreach w news
    (setq all  (append all (list (append (car recs) (list (nth 3 w) (setq k (1+ k)) (nth 2 w)))))
          recs (cdr recs)))
  (setq k 1000)
  (if onlayer
    (foreach w olds
      (setq r    (wnh-set-nth (wnh-set-nth (car recs) 10 T) 1 (nth 5 w))
            recs (cdr recs))
      ;; + (type order hasPath name)
      (setq all (append all (list (append r (list (nth 3 w) (setq k (1+ k)) (nth 2 w) (nth 4 w)))))))
    (foreach r (wnh-existing-wells (mapcar (function (lambda (n) (list (car n) (cadr n)))) news) secs)
      (setq all (append all (list (append r (list typ (setq k (1+ k)) T)))))))
  (setq bhs (wnh-assign-uwis all secs))
  (setq bhs (vl-remove-if-not
              (function (lambda (w) (or (not (nth 10 w)) (wnh-client-opt op 2))))
              bhs))
  (setq bhs (vl-sort bhs (function (lambda (a b) (< (nth 13 a) (nth 13 b))))))
  ;; bh = (key uwi ls sec twp rge point warnings sur bhLegal existing surPoint type order hasPath)
  (foreach bh bhs
    (setq tr  (list (nth 4 bh) (nth 5 bh))
          sl  (if (nth 15 bh) (list "") (wnh-strike-for bh tr strike smap))	; AER name: no strike lookup
          uwi (cond ((nth 1 bh)) ("100"))
          loc (strcat (nth 2 bh) "-" (nth 3 bh) "-" (car tr) "-" (cadr tr)))
    (setq out (cons (list (cond ((nth 15 bh)) ((wnh-build-name op uwi (nth 12 bh) (car sl) loc)))
                          nil
                          (append (nth 7 bh) (cdr sl))
                          (nth 8 bh)
                          (nth 9 bh)
                          (nth 10 bh)
                          (list op uwi (car sl) loc)
                          (nth 12 bh)
                          (nth 14 bh))
                    out)))
  (reverse out))


;;; ---- Report -------------------------------------------------------------------
(defun wnha-report (wells stuck notes / hdr s n)
  (setq hdr (vl-catch-all-apply 'wnh-header-texts nil))
  (if (vl-catch-all-error-p hdr) (setq hdr nil))
  (setq s "WNHAUTO\n")
  (if stuck
    (progn
      (setq s (strcat s "\nSTUCK (" (itoa (length stuck)) "):") n 0)
      (foreach x stuck (setq s (strcat s "\n  " (itoa (setq n (1+ n))) ". " x)))
      (setq s (strcat s "\n"))))
  (if wells
    (progn
      (setq s (strcat s "\nNames found:"))
      (foreach w wells
        (setq s (strcat s "\n  " (car w)
                        (if (nth 5 w) "  [existing]" "")
                        (cond ((null hdr) "")
                              ((member (car w) hdr) "   = same as page 1")
                              (T "   <> NOT on page 1"))))
        (foreach x (nth 2 w) (setq s (strcat s "\n      ! " x))))))
  (if wells (setq s (strcat s (wnha-surface-report wells hdr))))
  (if hdr
    (progn
      (setq s (strcat s "\n\nPage 1 now:"))
      (foreach h hdr
        (setq s (strcat s "\n  " h
                        (if (and wells (not (vl-some (function (lambda (w) (= (car w) h))) wells)))
                          "   <> not found by WNHAUTO" ""))))))
  (if notes
    (progn
      (setq s (strcat s "\n\nNotes:"))
      (foreach x notes (setq s (strcat s "\n  - " x)))))
  s)

;;; ---- LS from the ATS LSD polygons ---------------------------------------------
;;; While WNHAUTO finds the wells, WNH's wnh-legal-at (LSD by a 4 x 4 split
;;; from the section labels) is swapped for one that first asks: which ats_lsd
;;; polygon is this point inside? Its object data gives the LSD, Sec, Twp,
;;; Rge and Mer. Outside every polygon: a copy of WNH's way, and the point is noted.
;;; The edge distance (for the "near an LSD line" warning) is to the polygon's
;;; edge. Well Name Header.lsp itself is not changed; the swap is undone after.
(defun wnha-use-ats (on)
  (if on
    (progn
      (setq *wnha-ats* (wnha-ats-polys) *wnha-nolsd* nil *wnha-hits* 0)
      (if (and *wnha-ats* (not *wnha-orig-legal*))
        (setq *wnha-orig-legal* wnh-legal-at
              wnh-legal-at      wnha-legal-ats)))
    (if *wnha-orig-legal*
      (setq wnh-legal-at *wnha-orig-legal* *wnha-orig-legal* nil))))

;;; Same result as wnh-legal-at: (ls sec twp rge mer edgeDistance)
(defun wnha-legal-ats (pt secs / p hit)
  (setq p (wnh-2d pt))
  (if (setq hit (vl-some (function (lambda (x) (if (wnha-inside p (car x)) x))) *wnha-ats*))
    (progn
      (setq *wnha-hits* (1+ *wnha-hits*))
      (append (cdr hit) (list (wnha-edge-dist p (car hit)))))
    (progn
      (if (not (vl-some (function (lambda (q) (< (distance q p) 0.01))) *wnha-nolsd*))
        (setq *wnha-nolsd* (cons p *wnha-nolsd*)))
      (wnha-legal-labels pt secs))))

;;; Copy of WNH's wnh-legal-at (2026-12-08): LSD by a 4 x 4 split from the
;;; nearest section label. A copy, because AutoCAD won't call the original
;;; once it's been swapped out ("bad function"). Keep it in step with WNH.
(defun wnha-legal-labels (pt secs / best bd d c ev nv dx dy w h u v col row ls)
  (setq pt (wnh-2d pt) bd 1e99)
  (foreach s secs
    (setq d (distance pt (list (nth 4 s) (nth 5 s))))
    (if (< d bd) (setq bd d best s)))
  (if best
    (progn
      (setq c (list (nth 4 best) (nth 5 best)))
      (foreach s secs
        (setq d (distance c (list (nth 4 s) (nth 5 s))))
        (if (and (> d 1200.0) (< d 2100.0))
          (progn
            (setq dx (- (nth 4 s) (car c)) dy (- (nth 5 s) (cadr c)))
            (cond ((and (> (abs dx) (abs dy)) (null ev))
                   (setq ev (if (> dx 0) (list dx dy) (list (- dx) (- dy)))))
                  ((and (> (abs dy) (abs dx)) (null nv))
                   (setq nv (if (> dy 0) (list dx dy) (list (- dx) (- dy)))))))))
      (if (null ev) (setq ev '(1609.3 0.0)))
      (if (null nv) (setq nv '(0.0 1609.3)))
      (setq dx  (- (car pt) (car c))
            dy  (- (cadr pt) (cadr c))
            w   (distance '(0.0 0.0) ev)
            h   (distance '(0.0 0.0) nv)
            u   (/ (+ (* dx (car ev)) (* dy (cadr ev))) (* w w))
            v   (/ (+ (* dx (car nv)) (* dy (cadr nv))) (* h h))
            col (min 3 (max 0 (fix (* (+ u 0.5) 4))))
            row (min 3 (max 0 (fix (* (+ v 0.5) 4))))
            ls  (nth col (nth row '((4 3 2 1) (5 6 7 8) (12 11 10 9) (13 14 15 16)))))
      (list (itoa ls) (nth 0 best) (nth 1 best) (nth 2 best) (nth 3 best)
            (min (wnha-edge u w) (wnha-edge v h))))))

(defun wnha-edge (f size / q)
  (setq q (* (+ f 0.5) 4.0))
  (* (abs (- q (fix (+ q 0.5)))) (/ size 4.0)))

;;; ((vertices ls sec twp rge mer) ...) for each ats_lsd polygon with object data
(defun wnha-ats-polys (/ ss i en e v f r)
  (if (and (boundp 'ade_odgetfield) ade_odgetfield
           (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE") (cons 8 WNHA_ATS_LAYER) '(410 . "Model")))))
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq en (ssname ss i) e (entget en) i (1+ i) v nil)
        (foreach g e (if (= (car g) 10) (setq v (cons (wnh-2d (cdr g)) v))))
        (setq f (mapcar (function (lambda (c) (vl-catch-all-apply 'ade_odgetfield (list en WNHA_ATS_TABLE c 0))))
                        '("lsd" "sec" "twp" "rge" "mer")))
        (if (and (cddr v)
                 (not (vl-some (function (lambda (x) (or (null x) (vl-catch-all-error-p x)))) f)))
          (setq r (cons (cons (reverse v)
                              (mapcar (function (lambda (x) (itoa (if (numberp x) (fix (+ x 0.5)) (atoi x))))) f))
                        r))))))
  r)

;;; Is p inside the polygon v (ray casting)?
(defun wnha-inside (p v / n i j a b in)
  (setq n (length v) j (1- n) i 0)
  (while (< i n)
    (setq a (nth i v) b (nth j v))
    (if (and (/= (> (cadr a) (cadr p)) (> (cadr b) (cadr p)))
             (< (car p) (+ (car a) (/ (* (- (car b) (car a)) (- (cadr p) (cadr a))) (- (cadr b) (cadr a))))))
      (setq in (not in)))
    (setq j i i (1+ i)))
  in)

;;; Distance from p to the polygon's edge
(defun wnha-edge-dist (p v / d prev)
  (setq d 1e99 prev (last v))
  (foreach q v (setq d (min d (wnha-seg-dist p prev q)) prev q))
  d)

(defun wnha-seg-dist (p a b / dx dy l k)
  (setq dx (- (car b) (car a)) dy (- (cadr b) (cadr a)) l (+ (* dx dx) (* dy dy)))
  (if (= l 0.0)
    (distance p a)
    (progn
      (setq k (max 0.0 (min 1.0 (/ (+ (* (- (car p) (car a)) dx) (* (- (cadr p) (cadr a)) dy)) l))))
      (distance p (list (+ (car a) (* k dx)) (+ (cadr a) (* k dy)))))))


;;; ---- Surface locations ------------------------------------------------------
;;; Each well's surface LS comes from its well centre (same LSD split as the
;;; names). Shown once per surface location, new wells first, and compared
;;; with the "LS 5 Sec 6 Twp 57 Rge 1 W6M" line(s) on page 1. When page 1 is
;;; written, WNH puts the FIRST well's surface in the Sur LS / Sec / Twp /
;;; Rge and Mer properties, and the LS line's fields update.
(defun wnha-surface-report (wells hdr / surf p1 s leg)
  (setq surf (wnha-surfaces wells)
        p1   (if hdr (wnha-page1-ls))
        s    "\n\nSurface locations (from the well centres):")
  (foreach x surf
    (setq leg (car x)
          s   (strcat s "\n  " (if (cadr x) "Existing wells: " "New wells: ") (wnha-ls-str leg)
                      (cond ((null p1) "")
                            ((vl-some (function (lambda (p) (equal (wnha-ls-key (cadr p)) (wnha-ls-key leg)))) p1)
                             "   = same as page 1")
                            (T "   <> NOT on page 1"))))
    (if (and (nth 5 leg) (< (nth 5 leg) WNH_EDGE_WARN))
      (setq s (strcat s "\n      ! well centre only " (rtos (nth 5 leg) 2 0)
                      " m from an LSD line - check the LS (or road allowance)"))))
  (if (vl-some (function (lambda (x) (not (equal (wnha-ls-key (car x)) (wnha-ls-key (car (car surf))))))) surf)
    (setq s (strcat s "\n      ! more than one surface location: writing fills only the first"
                    " (Sur properties). Several blocks are on hold.")))
  (cond
    (p1
     (setq s (strcat s "\n  Page 1 LS line(s):"))
     (foreach p p1
       (setq s (strcat s "\n    " (car p)
                       (if (vl-some (function (lambda (x) (equal (wnha-ls-key (car x)) (wnha-ls-key (cadr p))))) surf)
                         "" "   <> not found by WNHAUTO")))))
    (hdr (setq s (strcat s "\n  (no \"LS .. Sec .. Twp .. Rge ..\" line found on page 1)"))))
  s)

;;; Distinct surface locations: ((legal existing) ...), new wells first
(defun wnha-surfaces (wells / out)
  (foreach w (append (vl-remove-if (function (lambda (w) (nth 5 w))) wells)
                     (vl-remove-if-not (function (lambda (w) (nth 5 w))) wells))
    (if (and (nth 3 w)
             (not (vl-some (function (lambda (o) (and (equal (wnha-ls-key (car o)) (wnha-ls-key (nth 3 w)))
                                                      (eq (cadr o) (nth 5 w)))))
                           out)))
      (setq out (append out (list (list (nth 3 w) (nth 5 w)))))))
  out)

;;; legal = (ls sec twp rge mer ...)
(defun wnha-ls-str (l)
  (strcat "LS " (nth 0 l) " Sec " (nth 1 l) " Twp " (nth 2 l) " Rge " (nth 3 l) " W" (nth 4 l) "M"))
(defun wnha-ls-key (l)
  (mapcar 'atoi (list (nth 0 l) (nth 1 l) (nth 2 l) (nth 3 l) (nth 4 l))))

;;; Page 1's LS lines, top first: ((text (ls sec twp rge mer)) ...)
(defun wnha-page1-ls (/ ss i e s p lst)
  (if (and *wnh-page1* (setq ss (ssget "_X" (list '(0 . "TEXT,MTEXT") (cons 410 *wnh-page1*)))))
    (progn
      (setq i 0)
      (while (< i (sslength ss))
        (setq e (entget (ssname ss i))
              i (1+ i)
              s (wnh-plain (wnh-strip-codes (wnh-text e))))
        (if (and (wcmatch (strcase s) "*LS *SEC *TWP *RGE *") (setq p (wnha-parse-ls s)))
          (setq lst (cons (list s p (cadr (wnh-dxf 10 e))) lst))))))
  (mapcar (function (lambda (x) (list (car x) (cadr x))))
          (vl-sort lst (function (lambda (a b) (> (caddr a) (caddr b)))))))

;;; "LS 5 Sec 6 Twp 57 Rge 1 W6M" -> ("5" "6" "57" "1" "6"), or nil
(defun wnha-parse-ls (s / toks p q r m)
  (setq toks (vl-remove "" (wnh-split (strcase s) " ")))
  (if (and (setq p (vl-position "LS" toks))
           (setq q (vl-position "SEC" toks))
           (setq r (vl-position "TWP" toks))
           (setq m (vl-position "RGE" toks))
           (nth (+ m 2) toks))
    (list (nth (1+ p) toks) (nth (1+ q) toks) (nth (1+ r) toks) (nth (1+ m) toks)
          (vl-string-trim "WM" (nth (+ m 2) toks)))))

(defun wnha-commas (lst / s)
  (setq s "")
  (foreach x lst (setq s (strcat s (if (= s "") "" ", ") x)))
  s)
(defun wnha-pt (p) (strcat (rtos (car p) 2 1) "," (rtos (cadr p) 2 1)))
(defun wnha-pts (lst / s)
  (setq s "")
  (foreach p lst (setq s (strcat s (if (= s "") "" "  ") (wnha-pt p))))
  s)

(princ "\nWNH Auto loaded. WNHLAYERS makes the trial layers; WNHAUTO finds the wells; WCFUTURE moves future well centres.")
(princ)
