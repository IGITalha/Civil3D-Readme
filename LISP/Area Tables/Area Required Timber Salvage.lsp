;;;=============================================================================
;;; Area Required Timber Salvage - 2019-01-11
;;; by Don Grout - don@dgsoftware.ca - 403-660-5542
;;; Updated by Talha Bhatti - talhayyc42@gmail.com
;;; 2026-11-30 - Layers are always put back if ARTS is cancelled (Esc) or
;;;              stops early ("No area polylines were found", any error)
;;; 2026-11-30 - Road width: only reads width text on Areas Linework-Text and
;;;              Centreline, strips MTEXT codes, and ASKS when none is found
;;;              (suggesting the nearest A/R label)
;;;            - Road length: warns when the centreline is missing (blank
;;;              instead of 0) or doesn't match area / width
;;;            - Stockpiles: new layer "Workspace Stockpile" -> "Stockpile" row
;;;            - Extensions: an old lease (Dids-Activities-Leases) inside the
;;;              pad splits Pad Site into (Existing) / (New), after asking
;;;            - Warnings: duplicate polylines, existing shapes that are copies
;;;              of a component, existing shapes crossing a component edge
;;;=============================================================================

(prompt "\nLoading... Area Required Timber Salvage")
(vl-load-com)
(if (not INTEGRATED_GEOMATICS_LIBRARY_LOADED) (if (not (load "O:/IGI/Cad Support/Visual LISP Development/Integrated Geomatics Library.lsp" nil)) (load "Integrated Geomatics Library.lsp")))


;;;=============================================================================
;;; Main command
(defun c:arts (/ lstAreaLayers lstCutLayers lstLengthLayers strLayerStateName ssAreas strCompany lstAreaTableData lstTimberTableData lstTimberSalvageTableData pntInsertion ss
	       *error* bLayersSaved strWarning)

  ;; Safety net: if ARTS stops before the end (Esc, "No area polylines were
  ;; found", or any error), put the user's layers back the way they were.
  ;; Without this every layer except the area layers stays OFF.
  (defun *error* (msg)
    (arts-restore-layers)
    (if	(not (wcmatch (strcase msg) "*BREAK*,*CANCEL*,*EXIT*,*QUIT*"))
      (princ (strcat "\nARTS stopped: " msg))
    ) ;_ end of if
    (princ "\nLayers restored.")
    (princ)
  ) ;_ end of defun

  (setvar "CMDECHO" 0)
  (setvar "TILEMODE" 1)

  (setq	lstAreaLayers	(list "Prop-AR"	"Prop-Riser" "Prop-RW" "Prop-WS" "Workspace" "Workspace Log Deck" "Workspace Bank Stabilization" "Workspace Borrow Pit" "Workspace Temp Industrial Access" "Workspace Stockpile" "Areas Linework-Road Allowance")
	lstCutLayers	(list "Areas Linework-Existing Cut" "Areas Linework-Existing Disposition" "Areas Linework-*")
	lstLengthLayers	(list "Areas Linework-Text and Centreline")
  ) ;_ end of setq


  (setq strLayerStateName "Area Required Timber Salvage")
  (layerstate-delete strLayerStateName)
  (layerstate-save strLayerStateName 3 nil)
  (setq bLayersSaved T)							; from here on, *error* restores the layers
  (command "_.LAYER"
	   "_OFF"
	   "*"
	   "_YES"
	   "_THAW"
	   (LM:lst->str (append lstAreaLayers lstCutLayers lstLengthLayers) ",")
	   "_ON"
	   (LM:lst->str (append lstAreaLayers lstCutLayers lstLengthLayers) ",")
	   ""
  ) ;_ end of command

  (if (not (setq ssAreas (arts-select-area-polylines lstAreaLayers)))
    (igl-alert-exit "No area polylines were found")
  ) ;_ end of if

  ;; Adjust zoom so everything is visible for the ssget funtion
  (if (acet-geom-zoom-for-select (acet-geom-ss-extents ssAreas t))
    (acet-ss-zoom-extents ssAreas)
  ) ;_ end of if

  (setq	ARTS_SITE_TYPE nil
	ARTS_EXTENSION nil						; asked once per run
	ARTS_WARNINGS  nil						; shown together at the end
  ) ;_ end of setq

  (arts-check-linework ssAreas)

  (if (arts-selection-has-site-p ssAreas)
    (setq strCompany "Standard")				; Pad/Riser/Well Site runs are always Standard
    (progn							; pure pipeline run (no Prop-WS polyline) - ask which pipeline standard
      (setq strCompany (dos_combolist
			  "Area Required Timber Salvage"
			  "Select Pipeline Standard:"
			  (list "Standard Pipeline" "Tourmaline Pipeline")
			) ;_ end of dos_combolist
      ) ;_ end of setq
      (if (not strCompany)
	(setq strCompany "Standard Pipeline")
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if

  (setq	lstAreaTableData          (arts-get-area-table-data ssAreas lstCutLayers lstLengthLayers)
	lstTimberTableData        (arts-get-timber-table-data ssAreas)
	lstTimberSalvageTableData (arts-get-timber-salvage-table-data ssAreas strCompany)
  ) ;_ end of setq

  (arts-restore-layers)

  (if ARTS_WARNINGS
    (progn
      (foreach strWarning ARTS_WARNINGS
	(princ (strcat "\nARTS WARNING: " strWarning))
      ) ;_ end of foreach
      (alert (strcat "ARTS found " (itoa (length ARTS_WARNINGS)) " thing(s) to check:\n\n- " (LM:lst->str ARTS_WARNINGS "\n\n- ")))
    ) ;_ end of progn
  ) ;_ end of if

  (igl-SwitchToPaperSpace)

  (setq	pntInsertion (nth 0 (acet-geom-view-points))
	ss	     (arts-draw-table pntInsertion lstAreaTableData lstTimberTableData lstTimberSalvageTableData strCompany)
  ) ;_ end of setq

  (igl-ss-drag-move ss pntInsertion "\nSpecify table location: ")
  (princ)
) ;_ end of defun


;;;=============================================================================
;;; Puts the user's layers back from the saved layer state, once.
;;; Uses c:arts's local variables (strLayerStateName, bLayersSaved), so it's
;;; safe to call from both the normal end of the command and *error*.
(defun arts-restore-layers ()
  (if bLayersSaved
    (progn
      (layerstate-restore strLayerStateName nil)
      (layerstate-delete strLayerStateName)
      (setq bLayersSaved nil)						; don't restore twice
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Allows the user to select the polylines
;;; Returns selection set
(defun arts-select-area-polylines (lstAreaLayers / ss)
  (setq	ss (LM:ssget "\nSelect area polylines: "
		     (list (list (cons 0 "*POLYLINE") (cons 8 (LM:lst->str lstAreaLayers ","))))
	   ) ;_ end of LM:ssget
  ) ;_ end of setq

  ss
) ;_ end of defun


;;;=============================================================================
;;; Checks whether the selection contains a Prop-WS (Pad/Riser/Well Site) polyline
;;; Returns T if a site polygon is present, nil if it's a pure pipeline selection
(defun arts-selection-has-site-p (ssAreas / ename bFound)
  (setq bFound nil)
  (foreach ename (acet-ss-to-list ssAreas)
    (if (acet-str-equal (vla-get-Layer (vlax-ename->vla-object ename)) "Prop-WS")
      (setq bFound T)
    ) ;_ end of if
  ) ;_ end of foreach

  bFound
) ;_ end of defun


;;;=============================================================================
;;; Calculates the area required table data
;;; Returns list of table data
(defun arts-get-area-table-data	(ssAreas lstCutLayers lstLengthLayers / lstDebugLengths ename IAcadLWPolyline strLayer nAreaHa nAreaAc nLength strPrefix lstAssoc lstTableData nTotalAreaHa nTotalAreaAc nTotalLength nConvAreaAc strHeader
				 strWidth nLeaseHa)
  (setq lstDebugLengths nil)

  ;; Get most of the table data
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  strLayer	  (vla-get-Layer IAcadLWPolyline)
	  nAreaHa	  (/ (vla-get-Area IAcadLWPolyline) 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor))
	  nLength	  nil
    ) ;_ end of setq

    (if	(and (not (acet-str-equal strLayer "Workspace"))
	     (not (acet-str-equal strLayer "Workspace Log Deck"))
             (not (acet-str-equal strLayer "Workspace Bank Stabilization"))
             (not (acet-str-equal strLayer "Workspace Borrow Pit"))
             (not (acet-str-equal strLayer "Workspace Temp Industrial Access"))
             (not (acet-str-equal strLayer "Workspace Stockpile"))
	) ;_ end of and
      (progn
	(cond ((acet-str-equal strLayer "Prop-AR") (setq strLayer "Access Road"))
	      ((acet-str-equal strLayer "Prop-RW") (setq strLayer "Right-of-Way"))
	      ((acet-str-equal strLayer "Prop-Riser") (setq strLayer " Riser Site"))	; space on the front to sort to the top
	      ((acet-str-equal strLayer "Prop-WS") (setq strLayer (arts-get-site-type)))
	      ((acet-str-equal strLayer "Areas Linework-Road Allowance")
	       (setq strLayer "Road Allowance"
		     nAreaHa  nil
	       ) ;_ end of setq
	      )
	) ;_ end of cond

	(if (or	(acet-str-equal strLayer "Access Road")
		(acet-str-equal strLayer "Right-of-Way")
	    ) ;_ end of or
	  (setq	strWidth  (arts-get-road-width IAcadLWPolyline lstLengthLayers)	; "15.00", "Variable Width" or ""
		nLength	  (arts-check-road-length
			    (acet-str-space-trim (strcat strWidth " " strLayer))
			    (arts-get-area-length IAcadLWPolyline lstLengthLayers)
			    nAreaHa
			    strWidth
			  ) ;_ end of arts-check-road-length
		strPrefix (igl-str-PadLeft strWidth 5 "0")			; zero on the front for sorting
		strLayer  (acet-str-space-trim (strcat strPrefix " " strLayer))
	  ) ;_ end of setq
	) ;_ end of if

	;; Extension: an old lease inside the pad splits it into (Existing) / (New)
	(if (and (acet-str-equal (vla-get-Layer IAcadLWPolyline) "Prop-WS")
		 (setq nLeaseHa (arts-get-old-lease-ha IAcadLWPolyline))
	    ) ;_ end of and
	  (setq	nLeaseHa     (acet-calc-round nLeaseHa 0.001)
		nAreaHa	     (- (acet-calc-round nAreaHa 0.001) nLeaseHa)	; so Existing + New = the pad, to the 0.001
		lstTableData (append lstTableData (list (list (strcat strLayer " (Existing)") nLeaseHa 0.0 nil)))
		strLayer     (strcat strLayer " (New)")
	  ) ;_ end of setq
	) ;_ end of if

	(if (or	(acet-str-equal strLayer "Road Allowance")
	    ) ;_ end of or
	  (setq	strPrefix (arts-get-area-prefix IAcadLWPolyline lstCutLayers)
		strPrefix (igl-str-PadLeft strPrefix 5 "9")			; nine on the front for sorting
		strLayer  (acet-str-space-trim (strcat strPrefix " " strLayer))
		nLength	  (arts-get-area-length IAcadLWPolyline lstLengthLayers)
	  ) ;_ end of setq
	) ;_ end of if

	(if nLength
	  (setq lstDebugLengths (append lstDebugLengths (list (strcat strLayer ": " (rtos nLength)))))
	  (setq lstDebugLengths (append lstDebugLengths (list (strcat strLayer ": ???"))))
	) ;_ end of if

	(setq lstAssoc (assoc strLayer lstTableData))
	(if (not lstAssoc)
	  (setq lstTableData (append lstTableData (list (list strLayer nAreaHa 0.0 nLength))))
	  (progn
	    (if	nAreaHa
	      (setq nAreaHa (+ nAreaHa (nth 1 lstAssoc)))
	    ) ;_ end of if
	    (setq nLength (if (and nLength (nth 3 lstAssoc))		; a missing length stays blank, not 0
			    (+ nLength (nth 3 lstAssoc))
			  ) ;_ end of if
	    ) ;_ end of setq
	    (setq lstTableData (subst (list strLayer nAreaHa 0.0 nLength) lstAssoc lstTableData))
	  ) ;_ end of progn
	) ;_ end of if
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of foreach

  (if lstDebugLengths
    (foreach strDebugLength (acad_strlsort lstDebugLengths)
      (prompt (strcat "\n" strDebugLength))
    ) ;_ end of foreach
  ) ;_ end of if

  ;; Round, convert and total values
  (setq	nTotalAreaHa 0.0
	nTotalAreaAc 0.0
	nTotalLength 0.0
  ) ;_ end of setq
  (foreach lstTableRow lstTableData
    (setq strLayer (nth 0 lstTableRow))

    (if	(setq nAreaHa (nth 1 lstTableRow))
      (setq nAreaAc	 (igl-convert-ha->ac nAreaHa)

	    nAreaHa	 (acet-calc-round nAreaHa 0.001)			; rounded to 3 decimals
	    nAreaAc	 (acet-calc-round nAreaAc 0.01)				; rounded to 2 decimals

	    nTotalAreaHa (+ nTotalAreaHa nAreaHa)
	    nTotalAreaAc (+ nTotalAreaAc nAreaAc)
      ) ;_ end of setq
      (setq nAreaAc nil)
    ) ;_ end of if

    (if	(setq nLength (nth 3 lstTableRow))
      (setq nLength	 (dos_ceil nLength)					; round up to next integer

	    nTotalLength (+ nTotalLength
			    (if	nLength
			      nLength
			      0.0
			    ) ;_ end of if
			 ) ;_ end of +
      ) ;_ end of setq
    ) ;_ end of if

    (setq lstTableData (subst (list strLayer nAreaHa nAreaAc nLength) lstTableRow lstTableData))
  ) ;_ end of foreach

  (setq	nConvAreaAc (igl-convert-ha->ac nTotalAreaHa)
	nConvAreaAc (acet-calc-round nConvAreaAc 0.01)				; rounded to 2 decimals
  ) ;_ end of setq

;;;  (if (/= nConvAreaAc nTotalAreaAc)
;;;    (alert (strcat "AREA REQUIRED\n\nTotal converted acres vs summed acres\ndifferent by " (igl-rtos (abs (- nConvAreaAc nTotalAreaAc)) 2 2)))
;;;  ) ;_ end of if

  (setq	lstTableData (isort lstTableData 0)
	lstTableData (mapcar '(lambda (x / strLayer)
				(setq strLayer (nth 0 x)			; remove prefix sort chars
				      strLayer (vl-string-left-trim "0 " strLayer)
				      strLayer (acet-str-replace "99999 " "" strLayer)
				) ;_ end of setq
				(list strLayer
				      (if (not (nth 1 x))
					"-"
					(igl-rtos (nth 1 x) 2 3)
				      ) ;_ end of if
				      (if (not (nth 2 x))
					"-"
					(igl-rtos (nth 2 x) 2 2)
				      ) ;_ end of if
				      (if (not (nth 3 x))
					"-"
					(igl-rtos (nth 3 x) 2 0)
				      ) ;_ end of if
				) ;_ end of list
			      ) ;_ end of lambda
			     lstTableData
		     ) ;_ end of mapcar
  ) ;_ end of setq

  (setq	strHeader (dos_combolist
		    "Area Required Timber Salvage"
		    "Select header:"
		    (list "AREA REQUIRED") ;_ end of list
		  ) ;_ end of dos_combolist
  ) ;_ end of setq
  (if (not strHeader)
    (setq strHeader "")
  ) ;_ end of if

  (append (list (list strHeader))
	  (list (list "" "Hectares" "Acres" "Length"))
	  lstTableData
	  (list	(list "Total"
		      (igl-rtos nTotalAreaHa 2 3)
		      (igl-rtos nConvAreaAc 2 2)
		      (if (> nTotalLength 0.0)
			(igl-rtos nTotalLength 2 0)
			"-"							; no lengths at all: blank, not 0
		      ) ;_ end of if
		) ;_ end of list
	  ) ;_ end of list
  ) ;_ end of append
) ;_ end of defun


;;;=============================================================================
;;; Prompts user for the kind of site it is
;;; Returns string
(defun arts-get-site-type (/ strType)
  (if (not ARTS_SITE_TYPE)
    (progn
      (setq strType (dos_combolist
		      "Area Required Timber Salvage"
		      "Select site type:"
		      (list "Pad Site" "Riser Site" "Well Site")
		    ) ;_ end of dos_combolist
      ) ;_ end of setq
      (if (not strType)
	(setq strType "Site")
      ) ;_ end of if

      (setq ARTS_SITE_TYPE (strcat " " strType))				; space on the front to sort to the top
    ) ;_ end of progn
  ) ;_ end of if

  ARTS_SITE_TYPE
) ;_ end of defun


;;;=============================================================================
;;; Searches for text inside the polyline
;;; Returns the found text string or "" if not found
(defun arts-get-area-prefix (IAcadLWPolyline lstCutLayers / lstPnts ss IAcadMText)
  (if (and
	(setq lstPnts (arts-get-Polyline-Coordinates IAcadLWPolyline))
	(setq ss (ssget "CP" lstPnts (list (cons 0 "*TEXT") (cons 8 (LM:lst->str lstCutLayers ",")))))
	(setq IAcadMText (vlax-ename->vla-object (ssname ss 0)))
      ) ;_ end of and
    (vla-get-TextString IAcadMText)
    ""
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Searchs for the length polyline inside of the area polyline
;;; Returns the length or 0.0 if not found
(defun arts-get-area-length (IAcadLWPolyline lstLengthLayers / IAcadLWPolyline2 lstPnts ss nLength)
  (setq IAcadLWPolyline2 (igl-offset-polyline-outwards IAcadLWPolyline 0.5))	; offset a little so WP can find the interior polyline
  (setq lstPnts (arts-get-Polyline-Coordinates IAcadLWPolyline2))
  (vla-Delete IAcadLWPolyline2)

  (setq ss (ssget "WP" lstPnts (list (cons 0 "LINE,*POLYLINE") (cons 8 (LM:lst->str lstLengthLayers ",")))))
  (setq nLength 0.0)
  (foreach ename (acet-ss-to-list ss)
    (setq IAcadLWPolyline2 (vlax-ename->vla-object ename))
    (setq nLength (+ nLength (/ (vla-get-Length IAcadLWPolyline2) (igl-get-combined-scale-factor))))
  ) ;_ end of foreach

  nLength
) ;_ end of defun


;;;=============================================================================
;;; 2026-11-30 additions: road width, length check, extension, warnings
;;;=============================================================================

;;;=============================================================================
;;; Adds a warning to the list shown at the end of ARTS (no repeats)
(defun arts-warn (strWarning)
  (if (not (member strWarning ARTS_WARNINGS))
    (setq ARTS_WARNINGS (append ARTS_WARNINGS (list strWarning)))
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Removes MTEXT formatting codes: "{\fArial|b1;10.00}" -> "10.00", "\P" -> " "
;;; Returns string
(defun arts-clean-text (str / i n c strOut)
  (setq	i      1
	n      (strlen str)
	strOut ""
  ) ;_ end of setq
  (while (<= i n)
    (setq c (substr str i 1))
    (cond
      ((member c '("{" "}")) (setq i (1+ i)))
      ((= c "\\")
       (setq c (substr str (1+ i) 1))
       (cond
	 ((member c '("P" "~")) (setq strOut (strcat strOut " ") i (+ i 2)))	; new line / hard space
	 ((member c '("\\" "{" "}")) (setq strOut (strcat strOut c) i (+ i 2)))	; escaped character
	 ((member c '("L" "l" "O" "o" "K" "k")) (setq i (+ i 2)))		; underline / overline / strike on-off
	 (T								; \f...; \H...; \C...; \A1; etc.
	  (while (and (<= i n) (/= (substr str i 1) ";")) (setq i (1+ i)))
	  (setq i (1+ i))
	 )
       ) ;_ end of cond
      )
      (T (setq strOut (strcat strOut c) i (1+ i)))
    ) ;_ end of cond
  ) ;_ end of while
  (vl-string-trim " \t" strOut)
) ;_ end of defun


;;;=============================================================================
;;; Reads a road width from text: "15", "15.00", "15m", "15.00 XYZ A/R" -> "15.00"
;;; "Variable Width ..." -> "Variable Width"
;;; Returns string, or nil if the text isn't a width
(defun arts-parse-width (str / strToken nPos nWidth)
  (setq str (arts-clean-text str))
  (cond
    ((wcmatch (strcase str) "VARIABLE*") "Variable Width")
    (T
     (setq nPos	    (vl-string-search " " str)
	   strToken (if nPos (substr str 1 nPos) str)
	   strToken (vl-string-right-trim "mM" strToken)
	   nWidth   (distof strToken 2)
     ) ;_ end of setq
     (if (and nWidth (> nWidth 0.0) (< nWidth 200.0))
       (igl-rtos nWidth 2 2)
     ) ;_ end of if
    )
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; Finds the width of the nearest A/R label (any layer, within 30 m of the road)
;;; Only used as the suggested answer when ARTS has to ask
;;; Returns string or nil
(defun arts-nearest-ar-width (IAcadLWPolyline / ss ename lstEnt pnt pntClose nDist nBest strWidth strBest)
  (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT") (410 . "Model") (1 . "*A/R*"))))
    (foreach ename (acet-ss-to-list ss)
      (setq lstEnt   (entget ename)
	    pnt	     (cdr (assoc 10 lstEnt))
	    pntClose (vlax-curve-getClosestPointTo IAcadLWPolyline pnt)
	    nDist    (distance (list (car pnt) (cadr pnt)) (list (car pntClose) (cadr pntClose)))
      ) ;_ end of setq
      (if (and (< nDist 30.0)
	       (or (not nBest) (< nDist nBest))
	       (setq strWidth (arts-parse-width (cdr (assoc 1 lstEnt))))
	  ) ;_ end of and
	(setq nBest   nDist
	      strBest strWidth
	) ;_ end of setq
      ) ;_ end of if
    ) ;_ end of foreach
  ) ;_ end of if
  strBest
) ;_ end of defun


;;;=============================================================================
;;; Gets the road width from the width text on Areas Linework-Text and Centreline
;;; inside the road. If there is none (or two different ones), highlights the
;;; road and asks, suggesting the nearest A/R label.
;;; Returns "15.00", "Variable Width" or "" (no width)
(defun arts-get-road-width (IAcadLWPolyline lstLengthLayers / lstPnts ss ename strWidth lstWidths strDefault strAnswer)
  (if (and (setq lstPnts (arts-get-Polyline-Coordinates IAcadLWPolyline))
	   (setq ss (ssget "CP" lstPnts (list (cons 0 "*TEXT") (cons 8 (LM:lst->str lstLengthLayers ",")))))
      ) ;_ end of and
    (foreach ename (acet-ss-to-list ss)
      (if (and (setq strWidth (arts-parse-width (vla-get-TextString (vlax-ename->vla-object ename))))
	       (not (member strWidth lstWidths))
	  ) ;_ end of and
	(setq lstWidths (append lstWidths (list strWidth)))
      ) ;_ end of if
    ) ;_ end of foreach
  ) ;_ end of if

  (if (= (length lstWidths) 1)
    (car lstWidths)
    (progn
      (if (> (length lstWidths) 1)
	(arts-warn (strcat "One road has " (itoa (length lstWidths)) " width texts (" (LM:lst->str lstWidths ", ")
			   "). Split the road into one polyline per width."
		   ) ;_ end of strcat
	) ;_ end of arts-warn
      ) ;_ end of if
      (setq strDefault (arts-nearest-ar-width IAcadLWPolyline)
	    ename      (vlax-vla-object->ename IAcadLWPolyline)
      ) ;_ end of setq
      (redraw ename 3)							; highlight the road
      (setq strAnswer (getstring T
				 (strcat "\nNo width text in the highlighted road. Road width (e.g. 15.00, V = Variable Width)"
					 (if strDefault (strcat " <" strDefault ">") " <none>")
					 ": "
				 ) ;_ end of strcat
		      ) ;_ end of getstring
      ) ;_ end of setq
      (redraw ename 4)
      (setq strWidth
	     (cond ((or (not strAnswer) (= strAnswer "")) strDefault)
		   ((wcmatch (strcase strAnswer) "V,VAR*") "Variable Width")
		   (T (arts-parse-width strAnswer))
	     ) ;_ end of cond
      ) ;_ end of setq
      (if (not strWidth)
	(progn
	  (arts-warn "A road has no width, so its row is just \"Access Road\". Put the width text on Areas Linework-Text and Centreline inside the road.")
	  ""
	) ;_ end of progn
	strWidth
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Checks a road length against area / width
;;; No centreline -> warning, and the length is left blank (nil) instead of 0
;;; Returns the length or nil
(defun arts-check-road-length (strRow nLength nAreaHa strWidth / nWidth nEstimate)
  (setq	nWidth	  (if (/= strWidth "") (distof strWidth 2))
	nEstimate (if (and nWidth (> nWidth 0.0) nAreaHa)
		    (/ (* nAreaHa 10000.0) nWidth)
		  ) ;_ end of if
  ) ;_ end of setq
  (cond
    ((or (not nLength) (< nLength 0.01))
     (arts-warn	(strcat	strRow
			": no centreline found on Areas Linework-Text and Centreline, so the length is left blank"
			(if nEstimate (strcat " (area / width = about " (igl-rtos nEstimate 2 0) " m)") "")
			"."
		) ;_ end of strcat
     ) ;_ end of arts-warn
     nil
    )
    ((and nEstimate
	  (> (abs (- nLength nEstimate)) (* 0.15 nEstimate))
	  (> (abs (- nLength nEstimate)) 5.0)
     ) ;_ end of and
     (arts-warn	(strcat	strRow ": centreline is " (igl-rtos nLength 2 0) " m but area / width = " (igl-rtos nEstimate 2 0)
			" m. Check the centreline belongs to this road."
		) ;_ end of strcat
     ) ;_ end of arts-warn
     nLength
    )
    (T nLength)
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; Is a 2D point inside a polygon (list of 2D points)? Ray casting.
(defun arts-point-in-polygon-p (pnt lstPoly / x y pntPrev bInside)
  (setq	x	(car pnt)
	y	(cadr pnt)
	pntPrev	(last lstPoly)
  ) ;_ end of setq
  (foreach pntThis lstPoly
    (if	(and (/= (> (cadr pntThis) y) (> (cadr pntPrev) y))
	     (< x
		(+ (car pntThis)
		   (/ (* (- (car pntPrev) (car pntThis)) (- y (cadr pntThis)))
		      (- (cadr pntPrev) (cadr pntThis))
		   ) ;_ end of /
		) ;_ end of +
	     ) ;_ end of <
	) ;_ end of and
      (setq bInside (not bInside))
    ) ;_ end of if
    (setq pntPrev pntThis)
  ) ;_ end of foreach
  bInside
) ;_ end of defun


;;;=============================================================================
;;; Coordinates of a polyline offset 0.5 m outwards (same tolerance ARTS uses
;;; for existing cut / disposition shapes)
(defun arts-get-buffered-coordinates (IAcadLWPolyline / IAcadLWPolyline2 lstPnts)
  (setq IAcadLWPolyline2 (igl-offset-polyline-outwards IAcadLWPolyline 0.5))
  (setq lstPnts (arts-get-Polyline-Coordinates IAcadLWPolyline2))
  (vla-Delete IAcadLWPolyline2)
  lstPnts
) ;_ end of defun


;;;=============================================================================
;;; Extension check: finds old leases (Dids-Activities-Leases) lying wholly
;;; inside the pad. Asks once per run whether to split the pad.
;;; Returns the old lease area in ground ha, or nil (no lease, or "No")
(defun arts-get-old-lease-ha (IAcadLWPolyline / ss lstPad nPadArea ename IAcadLease lstPnts nTotal strAnswer)
  (setq nTotal 0.0)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (8 . "Dids-Activities-Leases") (410 . "Model"))))
    (progn
      (setq lstPad   (arts-get-buffered-coordinates IAcadLWPolyline)
	    nPadArea (vla-get-Area IAcadLWPolyline)
      ) ;_ end of setq
      (foreach ename (acet-ss-to-list ss)
	(setq IAcadLease (vlax-ename->vla-object ename))
	(if (and (< (vla-get-Area IAcadLease) (* 0.98 nPadArea))	; not the pad itself
		 (> (vla-get-Area IAcadLease) 1.0)
		 (setq lstPnts (arts-get-Polyline-Coordinates IAcadLease))
		 (vl-every '(lambda (p) (arts-point-in-polygon-p p lstPad)) lstPnts)
	    ) ;_ end of and
	  (setq nTotal (+ nTotal (vla-get-Area IAcadLease)))
	) ;_ end of if
      ) ;_ end of foreach
    ) ;_ end of progn
  ) ;_ end of if
  (setq nTotal (/ nTotal 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor)))

  (if (> nTotal 0.0005)
    (progn
      (if (not ARTS_EXTENSION)
	(progn
	  (initget "Yes No")
	  (setq strAnswer (getkword (strcat "\nOld lease of " (igl-rtos nTotal 2 3)
					    " ha (Dids-Activities-Leases) is inside the pad. Split into Pad Site (Existing) / (New)? [Yes/No] <Yes>: "
				    ) ;_ end of strcat
			  ) ;_ end of getkword
	  ) ;_ end of setq
	  (setq ARTS_EXTENSION (if (= strAnswer "No") "No" "Yes"))
	) ;_ end of progn
      ) ;_ end of if
      (if (= ARTS_EXTENSION "Yes")
	nTotal
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Same shape? (same area and same extents, to 0.01)
(defun arts-same-shape-p (IAcadA IAcadB / pntMinA pntMaxA pntMinB pntMaxB)
  (vla-GetBoundingBox IAcadA 'pntMinA 'pntMaxA)
  (vla-GetBoundingBox IAcadB 'pntMinB 'pntMaxB)
  (and (equal (vla-get-Area IAcadA) (vla-get-Area IAcadB) 0.01)
       (equal (vlax-safearray->list pntMinA) (vlax-safearray->list pntMinB) 0.01)
       (equal (vlax-safearray->list pntMaxA) (vlax-safearray->list pntMaxB) 0.01)
  ) ;_ end of and
) ;_ end of defun


;;;=============================================================================
;;; Do two polylines' extents overlap?
(defun arts-extents-overlap-p (IAcadA IAcadB / pntMinA pntMaxA pntMinB pntMaxB)
  (vla-GetBoundingBox IAcadA 'pntMinA 'pntMaxA)
  (vla-GetBoundingBox IAcadB 'pntMinB 'pntMaxB)
  (setq	pntMinA	(vlax-safearray->list pntMinA)
	pntMaxA	(vlax-safearray->list pntMaxA)
	pntMinB	(vlax-safearray->list pntMinB)
	pntMaxB	(vlax-safearray->list pntMaxB)
  ) ;_ end of setq
  (and (<= (car pntMinA) (car pntMaxB))
       (<= (car pntMinB) (car pntMaxA))
       (<= (cadr pntMinA) (cadr pntMaxB))
       (<= (cadr pntMinB) (cadr pntMaxA))
  ) ;_ end of and
) ;_ end of defun


;;;=============================================================================
;;; Looks for linework problems that make the tables wrong without any error:
;;; - the same polyline selected twice (counted twice)
;;; - an Existing Cut / Disposition shape that is a copy of a component
;;; - an Existing Cut / Disposition shape crossing a component edge (ignored)
(defun arts-2d (pnt) (list (car pnt) (cadr pnt)))

(defun arts-check-linework (ssAreas / lstComps lstRest IAcadA IAcadB ssExisting lstBuffer lstOwn lstPnts nInside nOutside)
  (setq	lstComps (vl-remove-if
		   '(lambda (o) (acet-str-equal (vla-get-Layer o) "Areas Linework-Road Allowance"))
		   (mapcar 'vlax-ename->vla-object (acet-ss-to-list ssAreas))
		 ) ;_ end of vl-remove-if
	lstRest	 lstComps
  ) ;_ end of setq

  ;; More than one pad selected (old design copies are often left elsewhere in the drawing)
  (if (> (length (vl-remove-if-not '(lambda (o) (acet-str-equal (vla-get-Layer o) "Prop-WS")) lstComps)) 1)
    (arts-warn "More than one Prop-WS polyline is selected, so their areas are added together. If one is an old design copy, run ARTS again without it.")
  ) ;_ end of if

  ;; Duplicates in the selection
  (while lstRest
    (setq IAcadA  (car lstRest)
	  lstRest (cdr lstRest)
    ) ;_ end of setq
    (foreach IAcadB lstRest
      (if (arts-same-shape-p IAcadA IAcadB)
	(arts-warn (strcat "Two identical polylines on " (vla-get-Layer IAcadA) " (" (vla-get-Layer IAcadB)
			   ") are selected, so that area is counted twice. Delete the copy and run ARTS again."
		   ) ;_ end of strcat
	) ;_ end of arts-warn
      ) ;_ end of if
    ) ;_ end of foreach
  ) ;_ end of while

  ;; Existing cut / disposition shapes
  (if (setq ssExisting (ssget "_X"
			      '((0 . "LWPOLYLINE")
				(8 . "Areas Linework-Existing Cut,Areas Linework-Existing Disposition")
				(410 . "Model")
			       )
		       ) ;_ end of ssget
      ) ;_ end of setq
    (foreach IAcadA lstComps
      (setq lstBuffer nil)
      (foreach IAcadB (mapcar 'vlax-ename->vla-object (acet-ss-to-list ssExisting))
	(if (arts-extents-overlap-p IAcadA IAcadB)
	  (cond
	    ((arts-same-shape-p IAcadA IAcadB)
	     (arts-warn	(strcat	"A shape on " (vla-get-Layer IAcadB) " is an exact copy of the " (vla-get-Layer IAcadA)
				" polyline, so ARTS counts all of it as existing. Draw the real existing area instead."
			) ;_ end of strcat
	     ) ;_ end of arts-warn
	    )
	    (T
	     (if (not lstBuffer)
	       (setq lstBuffer (arts-get-buffered-coordinates IAcadA)
		     lstOwn    (arts-get-Polyline-Coordinates IAcadA)
	       ) ;_ end of setq
	     ) ;_ end of if
	     ;; crosses = some corners well inside (> 0.5 m from the edge) and some outside the 0.5 m tolerance.
	     ;; A shape that only touches the edge (a neighbouring component's cut) isn't flagged.
	     (setq lstPnts (arts-get-Polyline-Coordinates IAcadB)
		   nInside (length (vl-remove-if-not
				     '(lambda (p)
					(and (arts-point-in-polygon-p p lstOwn)
					     (> (distance p (arts-2d (vlax-curve-getClosestPointTo IAcadA (list (car p) (cadr p) 0.0)))) 0.5)
					) ;_ end of and
				      ) ;_ end of lambda
				     lstPnts
				   ) ;_ end of vl-remove-if-not
			   ) ;_ end of length
		   nOutside (length (vl-remove-if '(lambda (p) (arts-point-in-polygon-p p lstBuffer)) lstPnts))
	     ) ;_ end of setq
	     (if (and (> nInside 0) (> nOutside 0))
	       (arts-warn (strcat "A shape on " (vla-get-Layer IAcadB) " crosses the edge of the " (vla-get-Layer IAcadA)
				  " polyline, so ARTS ignores it and that row's existing area is too small. Split the shape at the edge."
			  ) ;_ end of strcat
	       ) ;_ end of arts-warn
	     ) ;_ end of if
	    )
	  ) ;_ end of cond
	) ;_ end of if
      ) ;_ end of foreach
    ) ;_ end of foreach
  ) ;_ end of if
  (princ)
) ;_ end of defun


;;;=============================================================================
;;; Calculates the timber salvage table data
;;; Returns list of table data
(defun arts-get-timber-table-data (ssAreas / ename IAcadLWPolyline strLayer nNewHa nNewAc nExistHa nExistAc nDispHa nDispAc lstAssoc lstCuts lstTableData nTotalNewHa nTotalNewAc nTotalExistHa
				   nTotalExistAc nTotalDispHa nTotalDispAc lstTableRow nConvNewAc nConvExistAc nConvDispAc)
  ;; Get most of the table data
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  strLayer	  (vla-get-Layer IAcadLWPolyline)
	  nNewHa	  (/ (vla-get-Area IAcadLWPolyline) 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor))
    ) ;_ end of setq

    (cond ((acet-str-equal strLayer "Prop-AR") (setq strLayer "Access Road"))
	  ((acet-str-equal strLayer "Prop-RW") (setq strLayer " Right-of-Way"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-Riser") (setq strLayer " Riser Site"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-WS") (setq strLayer (arts-get-site-type)))
	  ((acet-str-equal strLayer "Workspace") (setq strLayer "TWS"))
	  ((acet-str-equal strLayer "Workspace Log Deck") (setq strLayer "Log Deck"))
          ((acet-str-equal strLayer "Workspace Bank Stabilization") (setq strLayer "Bank Stabilization"))
          ((acet-str-equal strLayer "Workspace Borrow Pit") (setq strLayer "Borrow Pit"))
          ((acet-str-equal strLayer "Workspace Temp Industrial Access") (setq strLayer "TIA"))
          ((acet-str-equal strLayer "Workspace Stockpile") (setq strLayer "Stockpile"))
	  ((acet-str-equal strLayer "Areas Linework-Road Allowance") (setq strLayer nil))
    ) ;_ end of cond

    (if	strLayer
      (progn
	(setq lstAssoc (assoc strLayer lstTableData))
	(if (not lstAssoc)
	  (setq lstTableData (append lstTableData (list (list strLayer nNewHa 0.0 0.0 0.0 0.0 0.0))))
	  (progn
	    (setq nNewHa (+ nNewHa (nth 1 lstAssoc)))
	    (setq lstTableData (subst (list strLayer nNewHa 0.0 0.0 0.0 0.0 0.0) lstAssoc lstTableData))
	  ) ;_ end of progn
	) ;_ end of if
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of foreach

  ;; Subtract the existing areas
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  strLayer	  (vla-get-Layer IAcadLWPolyline)
    ) ;_ end of setq

    (cond ((acet-str-equal strLayer "Prop-AR") (setq strLayer "Access Road"))
	  ((acet-str-equal strLayer "Prop-RW") (setq strLayer " Right-of-Way"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-Riser") (setq strLayer " Riser Site"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-WS") (setq strLayer (arts-get-site-type)))
	  ((acet-str-equal strLayer "Workspace") (setq strLayer "TWS"))
	  ((acet-str-equal strLayer "Workspace Log Deck") (setq strLayer "Log Deck"))
          ((acet-str-equal strLayer "Workspace Bank Stabilization") (setq strLayer "Bank Stabilization"))
          ((acet-str-equal strLayer "Workspace Borrow Pit") (setq strLayer "Borrow Pit"))
          ((acet-str-equal strLayer "Workspace Temp Industrial Access") (setq strLayer "TIA"))
          ((acet-str-equal strLayer "Workspace Stockpile") (setq strLayer "Stockpile"))
	  ((acet-str-equal strLayer "Areas Linework-Road Allowance") (setq strLayer nil))
    ) ;_ end of cond

    (if	strLayer
      (progn
	(setq lstAssoc	   (assoc strLayer lstTableData)
	      lstCuts	   (arts-get-area-cuts IAcadLWPolyline)
	      nNewHa	   (- (nth 1 lstAssoc) (nth 1 lstCuts)) ; (nth 0 lstCuts)
	      nExistHa	   (+ (nth 3 lstAssoc) (nth 0 lstCuts))
	      nDispHa	   (+ (nth 5 lstAssoc) (nth 1 lstCuts))
	      lstTableData (subst (list strLayer nNewHa 0.0 nExistHa 0.0 nDispHa 0.0) lstAssoc lstTableData)
	) ;_ end of setq
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of foreach

  ;; Round, convert and total values
  (setq	nTotalNewHa   0.0
	nTotalNewAc   0.0
	nTotalExistHa 0.0
	nTotalExistAc 0.0
	nTotalDispHa  0.0
	nTotalDispAc  0.0
  ) ;_ end of setq
  (foreach lstTableRow lstTableData
    (setq strLayer	(nth 0 lstTableRow)

	  nNewHa	(nth 1 lstTableRow)
	  nNewAc	(igl-convert-ha->ac nNewHa)
	  nExistHa	(nth 3 lstTableRow)
	  nExistAc	(igl-convert-ha->ac nExistHa)
	  nDispHa	(nth 5 lstTableRow)
	  nDispAc	(igl-convert-ha->ac nDispHa)

	  nNewHa	(acet-calc-round nNewHa 0.001)				; rounded to 3 decimals
	  nNewAc	(acet-calc-round nNewAc 0.01)				; rounded to 2 decimals
	  nExistHa	(acet-calc-round nExistHa 0.001)			; rounded to 3 decimals
	  nExistAc	(acet-calc-round nExistAc 0.01)				; rounded to 2 decimals
	  nDispHa	(acet-calc-round nDispHa 0.001)				; rounded to 3 decimals
	  nDispAc	(acet-calc-round nDispAc 0.01)				; rounded to 2 decimals

	  nTotalNewHa	(+ nTotalNewHa nNewHa)
	  nTotalNewAc	(+ nTotalNewAc nNewAc)
	  nTotalExistHa	(+ nTotalExistHa nExistHa)
	  nTotalExistAc	(+ nTotalExistAc nExistAc)
	  nTotalDispHa	(+ nTotalDispHa nDispHa)
	  nTotalDispAc	(+ nTotalDispAc nDispAc)

	  lstTableData	(subst (list strLayer nNewHa nNewAc nExistHa nExistAc nDispHa nDispAc) lstTableRow lstTableData)
    ) ;_ end of setq
  ) ;_ end of foreach

  (setq	nConvNewAc   (igl-convert-ha->ac nTotalNewHa)
	nConvNewAc   (acet-calc-round nConvNewAc 0.01)				; rounded to 2 decimals
	nConvExistAc (igl-convert-ha->ac nTotalExistHa)
	nConvExistAc (acet-calc-round nConvExistAc 0.01)			; rounded to 2 decimals
	nConvDispAc  (igl-convert-ha->ac nTotalDispHa)
	nConvDispAc  (acet-calc-round nConvDispAc 0.01)				; rounded to 2 decimals
  ) ;_ end of setq

;;;  (if (/= nConvNewAc nTotalNewAc)
;;;    (alert (strcat "TIMBER SALVAGE NEW CUT\n\nTotal converted acres vs summed acres\ndifferent by " (igl-rtos (abs (- nConvNewAc nTotalNewAc)) 2 2)))
;;;  ) ;_ end of if
;;;  (if (/= nConvExistAc nTotalExistAc)
;;;    (alert (strcat "TIMBER SALVAGE EXISTING CUT\n\nTotal converted acres vs summed acres\ndifferent by " (igl-rtos (abs (- nConvExistAc nTotalExistAc)) 2 2)))
;;;  ) ;_ end of if
;;;  (if (/= nConvDispAc nTotalDispAc)
;;;    (alert (strcat "TIMBER SALVAGE DISPOSITIONS\n\nTotal converted acres vs summed acres\ndifferent by " (igl-rtos (abs (- nConvDispAc nTotalDispAc)) 2 2)))
;;;  ) ;_ end of if

  (setq	lstTableData (isort lstTableData 0)
	lstTableData (mapcar '(lambda (x)
				(list (vl-string-left-trim "0 " (nth 0 x))	; remove prefix sort chars
				      (igl-rtos (nth 1 x) 2 3)
				      (igl-rtos (nth 2 x) 2 2)
;;;				      (igl-rtos (nth 3 x) 2 3)
;;;				      (igl-rtos (nth 4 x) 2 2)
				      (igl-rtos (nth 5 x) 2 3)
				      (igl-rtos (nth 6 x) 2 2)
				) ;_ end of list
			      ) ;_ end of lambda
			     lstTableData
		     ) ;_ end of mapcar
  ) ;_ end of setq

  (append (list (list "DISPOSITION AREAS (APPROXIMATE)"))
	  (list (list "" "Outside Existing" "" "Within Existing" "")) ; "New Cut Within Existing Dispositions" ""
	  (list (list "" "Hectares" "Acres" "Hectares" "Acres")) ; "Hectares" "Acres"
	  lstTableData
	  (list	(list "Total"
		      (igl-rtos nTotalNewHa 2 3)
		      (igl-rtos nConvNewAc 2 2)
;;;		      (igl-rtos nTotalExistHa 2 3)
;;;		      (igl-rtos nConvExistAc 2 2)
		      (igl-rtos nTotalDispHa 2 3)
		      (igl-rtos nConvDispAc 2 2)
		) ;_ end of list
	  ) ;_ end of list
  ) ;_ end of append
) ;_ end of defun


;;;=============================================================================
;;; Calculates the timber salvage table data (New Cut vs. Existing Cut)
;;; strCompany "Standard" -> Hectares & Acres columns for New Cut / Existing Cut
;;; strCompany "Tourmaline Pipeline" -> Hectares-only columns for New Cut / Existing Cut / Total
;;; Returns list of table data
(defun arts-get-timber-salvage-table-data (ssAreas strCompany / ename IAcadLWPolyline strLayer nNewHa nNewAc nExistHa nExistAc lstAssoc lstCuts lstTableData nTotalNewHa
					    nTotalNewAc nTotalExistHa nTotalExistAc lstTableRow nConvNewAc nConvExistAc nTotalTotalHa)
  ;; Get most of the table data
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  strLayer	  (vla-get-Layer IAcadLWPolyline)
	  nNewHa	  (/ (vla-get-Area IAcadLWPolyline) 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor))
    ) ;_ end of setq

    (cond ((acet-str-equal strLayer "Prop-AR") (setq strLayer "Access Road"))
	  ((acet-str-equal strLayer "Prop-RW") (setq strLayer " Right-of-Way"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-Riser") (setq strLayer " Riser Site"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-WS") (setq strLayer (arts-get-site-type)))
	  ((acet-str-equal strLayer "Workspace") (setq strLayer "TWS"))
	  ((acet-str-equal strLayer "Workspace Log Deck") (setq strLayer "Log Deck"))
          ((acet-str-equal strLayer "Workspace Bank Stabilization") (setq strLayer "Bank Stabilization"))
          ((acet-str-equal strLayer "Workspace Borrow Pit") (setq strLayer "Borrow Pit"))
          ((acet-str-equal strLayer "Workspace Temp Industrial Access") (setq strLayer "TIA"))
          ((acet-str-equal strLayer "Workspace Stockpile") (setq strLayer "Stockpile"))
	  ((acet-str-equal strLayer "Areas Linework-Road Allowance") (setq strLayer nil))
    ) ;_ end of cond

    (if	strLayer
      (progn
	(setq lstAssoc (assoc strLayer lstTableData))
	(if (not lstAssoc)
	  (setq lstTableData (append lstTableData (list (list strLayer nNewHa 0.0 0.0 0.0))))
	  (progn
	    (setq nNewHa (+ nNewHa (nth 1 lstAssoc)))
	    (setq lstTableData (subst (list strLayer nNewHa 0.0 0.0 0.0) lstAssoc lstTableData))
	  ) ;_ end of progn
	) ;_ end of if
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of foreach

  ;; Subtract the existing cut areas
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  strLayer	  (vla-get-Layer IAcadLWPolyline)
    ) ;_ end of setq

    (cond ((acet-str-equal strLayer "Prop-AR") (setq strLayer "Access Road"))
	  ((acet-str-equal strLayer "Prop-RW") (setq strLayer " Right-of-Way"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-Riser") (setq strLayer " Riser Site"))	; space on the front to sort to the top
	  ((acet-str-equal strLayer "Prop-WS") (setq strLayer (arts-get-site-type)))
	  ((acet-str-equal strLayer "Workspace") (setq strLayer "TWS"))
	  ((acet-str-equal strLayer "Workspace Log Deck") (setq strLayer "Log Deck"))
          ((acet-str-equal strLayer "Workspace Bank Stabilization") (setq strLayer "Bank Stabilization"))
          ((acet-str-equal strLayer "Workspace Borrow Pit") (setq strLayer "Borrow Pit"))
          ((acet-str-equal strLayer "Workspace Temp Industrial Access") (setq strLayer "TIA"))
          ((acet-str-equal strLayer "Workspace Stockpile") (setq strLayer "Stockpile"))
	  ((acet-str-equal strLayer "Areas Linework-Road Allowance") (setq strLayer nil))
    ) ;_ end of cond

    (if	strLayer
      (progn
	(setq lstAssoc	   (assoc strLayer lstTableData)
	      lstCuts	   (arts-get-area-cuts IAcadLWPolyline)
	      nNewHa	   (- (nth 1 lstAssoc) (nth 0 lstCuts))	; total minus existing cut overlap
	      nExistHa	   (+ (nth 3 lstAssoc) (nth 0 lstCuts))	; existing cut overlap
	      lstTableData (subst (list strLayer nNewHa 0.0 nExistHa 0.0) lstAssoc lstTableData)
	) ;_ end of setq
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of foreach

  ;; Round, convert and total values
  (setq	nTotalNewHa   0.0
	nTotalNewAc   0.0
	nTotalExistHa 0.0
	nTotalExistAc 0.0
  ) ;_ end of setq
  (foreach lstTableRow lstTableData
    (setq strLayer	(nth 0 lstTableRow)

	  nNewHa	(nth 1 lstTableRow)
	  nNewAc	(igl-convert-ha->ac nNewHa)
	  nExistHa	(nth 3 lstTableRow)
	  nExistAc	(igl-convert-ha->ac nExistHa)

	  nNewHa	(acet-calc-round nNewHa 0.001)				; rounded to 3 decimals
	  nNewAc	(acet-calc-round nNewAc 0.01)				; rounded to 2 decimals
	  nExistHa	(acet-calc-round nExistHa 0.001)			; rounded to 3 decimals
	  nExistAc	(acet-calc-round nExistAc 0.01)				; rounded to 2 decimals

	  nTotalNewHa	(+ nTotalNewHa nNewHa)
	  nTotalNewAc	(+ nTotalNewAc nNewAc)
	  nTotalExistHa	(+ nTotalExistHa nExistHa)
	  nTotalExistAc	(+ nTotalExistAc nExistAc)

	  lstTableData	(subst (list strLayer nNewHa nNewAc nExistHa nExistAc) lstTableRow lstTableData)
    ) ;_ end of setq
  ) ;_ end of foreach

  (setq	nConvNewAc   (igl-convert-ha->ac nTotalNewHa)
	nConvNewAc   (acet-calc-round nConvNewAc 0.01)				; rounded to 2 decimals
	nConvExistAc (igl-convert-ha->ac nTotalExistHa)
	nConvExistAc (acet-calc-round nConvExistAc 0.01)			; rounded to 2 decimals
  ) ;_ end of setq

  (setq lstTableData (isort lstTableData 0))

  (if (acet-str-equal strCompany "Tourmaline Pipeline")
    (progn
      (setq nTotalTotalHa 0.0)
      (setq lstTableData (mapcar '(lambda (x / nHa nHb)
				     (setq nHa (nth 1 x)
					   nHb (nth 3 x)
					   nTotalTotalHa (+ nTotalTotalHa nHa nHb)
				     ) ;_ end of setq
				     (list (vl-string-left-trim "0 " (nth 0 x))	; remove prefix sort chars
					   (igl-rtos nHa 2 3)
					   (igl-rtos nHb 2 3)
					   (igl-rtos (+ nHa nHb) 2 3)
				     ) ;_ end of list
				   ) ;_ end of lambda
				  lstTableData
			  ) ;_ end of mapcar
      ) ;_ end of setq

      (append (list (list "TIMBER SALVAGE (APPROXIMATE)"))
	      (list (list "" "New Cut" "Existing Cut" "Total"))
	      (list (list "" "Hectares" "Hectares" "Hectares"))
	      lstTableData
	      (list (list ""
			  ""
			  ""
			  (igl-rtos nTotalTotalHa 2 3)
		    ) ;_ end of list
	      ) ;_ end of list
      ) ;_ end of append
    )
    (progn
      (setq lstTableData (mapcar '(lambda (x)
				     (list (vl-string-left-trim "0 " (nth 0 x))	; remove prefix sort chars
					   (igl-rtos (nth 1 x) 2 3)
					   (igl-rtos (nth 2 x) 2 2)
					   (igl-rtos (nth 3 x) 2 3)
					   (igl-rtos (nth 4 x) 2 2)
				     ) ;_ end of list
				   ) ;_ end of lambda
				  lstTableData
			  ) ;_ end of mapcar
      ) ;_ end of setq

      (append (list (list "TIMBER SALVAGE (APPROXIMATE)"))
	      (list (list "" "New Cut" "" "Existing Cut" ""))
	      (list (list "" "Hectares" "Acres" "Hectares" "Acres"))
	      lstTableData
	      (list (list "Total"
			  (igl-rtos nTotalNewHa 2 3)
			  (igl-rtos nConvNewAc 2 2)
			  (igl-rtos nTotalExistHa 2 3)
			  (igl-rtos nConvExistAc 2 2)
		    ) ;_ end of list
	      ) ;_ end of list
      ) ;_ end of append
    )
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Searchs for the length polyline inside of the area polyline
;;; Returns the length or 0.0 if not found
(defun arts-get-area-cuts (IAcadLWPolyline / lstPnts nTotalExistHa nTotalDispHa ssAreas ename nAreaHa)
  (setq IAcadLWPolyline (igl-offset-polyline-outwards IAcadLWPolyline 0.5))	; offset a little so WP can find the interior polyline
  (setq lstPnts (arts-get-Polyline-Coordinates IAcadLWPolyline))
  (vla-Delete IAcadLWPolyline)

  (setq	nTotalExistHa 0.0
	nTotalDispHa  0.0
  ) ;_ end of setq

  (setq ssAreas (ssget "WP" lstPnts (list (cons 0 "*POLYLINE") (cons 8 "Areas Linework-Existing Cut"))))
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  nAreaHa	  (/ (vla-get-Area IAcadLWPolyline) 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor))
	  nTotalExistHa	  (+ nTotalExistHa nAreaHa)
    ) ;_ end of setq
  ) ;_ end of foreach

  (setq ssAreas (ssget "WP" lstPnts (list (cons 0 "*POLYLINE") (cons 8 "Areas Linework-Existing Disposition"))))
  (foreach ename (acet-ss-to-list ssAreas)
    (setq IAcadLWPolyline (vlax-ename->vla-object ename)
	  nAreaHa	  (/ (vla-get-Area IAcadLWPolyline) 10000.0 (igl-get-combined-scale-factor) (igl-get-combined-scale-factor))
	  nTotalDispHa	  (+ nTotalDispHa nAreaHa)
    ) ;_ end of setq
  ) ;_ end of foreach

  (list nTotalExistHa nTotalDispHa)
) ;_ end of defun


;;;=============================================================================
;;; Gets the coordinates of a polyline
;;; Returns list of 2D points
(defun arts-get-Polyline-Coordinates (IAcadLWPolyline / bHasArcs lstCoords resolution dist pnt)
  ;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/check-if-polyline-includes-arcs/td-p/7099009
  (setq	bHasArcs (not
		   (apply '=
			  (cons	0.0
				(mapcar	'cdr
					(vl-remove-if-not '(lambda (x) (= (car x) 42)) (entget (vlax-vla-object->ename IAcadLWPolyline)))
				) ;_ end of mapcar
			  ) ;_ end of cons
		   ) ;_ end of apply
		 ) ;_ end of not
  ) ;_ end of setq

  (if (= bHasArcs nil)
    (setq lstCoords (LM:lst->2DPoint (igl-get-Coordinates IAcadLWPolyline)))
    (progn
      ;; Doesn't work when the polyline has an arc in it as all we get are the arc endoints
      ;; So step through the polyline with points at the specified resolution
      ;; Note that this will cut off the corners of the polyline...
      (setq resolution (/ (vla-get-Length IAcadLWPolyline) 1000.0))
      (setq resolution (min resolution 1.0))

      (setq dist 0.0)
      (while (setq pnt (vlax-curve-getPointAtDist IAcadLWPolyline dist))
	(setq lstCoords (append lstCoords (list (list (nth 0 pnt) (nth 1 pnt)))))
	(setq dist (+ dist resolution))
      ) ;_ end of while
    ) ;_ end of progn
  ) ;_ end of if

  lstCoords
) ;_ end of defun


;;;=============================================================================
;;; Draws the area required, disposition and timber salvage tables
;;; Returns selection set of IAcadTable, IAcadLWPolyline & IAcadWipeout
(defun arts-draw-table (pntTable lstAreaTableData lstTimberTableData lstTimberSalvageTableData strCompany / IAcadTable1 IAcadTable2 IAcadTable3 lstExtents pntLL pntTable2 ss)
  (setq IAcadTable1 (igl-table-AddStandard pntTable lstAreaTableData (list -56.95 -13.0 -13.0 -13.0)))
  (vla-SetRowHeight IAcadTable1 0 5.0)
  (vla-SetRowHeight IAcadTable1 1 4.0)
  (vla-SetAlignment IAcadTable1 acDataRow acMiddleCenter)
  (igl-table-SetColumnAlignment IAcadTable1 0 2 acMiddleLeft)

  (setq	lstExtents (acet-ent-geomextents (vlax-vla-object->ename IAcadTable1))
	pntLL	   (nth 0 lstExtents)
        pntTable   (polar pntLL (acet-dtor 270.0) 1.0)
  ) ;_ end of setq

  (setq IAcadTable2 (igl-table-AddStandard pntTable lstTimberTableData (list -43.95 -13.0 -13.0 -13.0 -13.0)))
  (vla-MergeCells IAcadTable2 1 2 0 0)
  (vla-MergeCells IAcadTable2 1 1 1 2)
  (vla-MergeCells IAcadTable2 1 1 3 4)
;;;  (vla-MergeCells IAcadTable2 1 1 5 6)
  (vla-SetRowHeight IAcadTable2 0 5.0)
  (vla-SetRowHeight IAcadTable2 1 4.0)
  (vla-SetAlignment IAcadTable2 acDataRow acMiddleCenter)
  (igl-table-SetColumnAlignment IAcadTable2 0 2 acMiddleLeft)

  (setq	lstExtents (acet-ent-geomextents (vlax-vla-object->ename IAcadTable2))
	pntLL	   (nth 0 lstExtents)
        pntTable2  (polar pntLL (acet-dtor 270.0) 1.0)
  ) ;_ end of setq

  (if (acet-str-equal strCompany "Tourmaline Pipeline")
    (progn
      (setq IAcadTable3 (igl-table-AddStandard pntTable2 lstTimberSalvageTableData (list -43.95 -14.0 -24.0 -14.0)))
      (vla-MergeCells IAcadTable3 1 2 0 0)
    )
    (progn
      (setq IAcadTable3 (igl-table-AddStandard pntTable2 lstTimberSalvageTableData (list -43.95 -13.0 -13.0 -13.0 -13.0)))
      (vla-MergeCells IAcadTable3 1 2 0 0)
      (vla-MergeCells IAcadTable3 1 1 1 2)
      (vla-MergeCells IAcadTable3 1 1 3 4)
    )
  ) ;_ end of if
  (vla-SetRowHeight IAcadTable3 0 5.0)
  (vla-SetRowHeight IAcadTable3 1 4.0)
  (vla-SetAlignment IAcadTable3 acDataRow acMiddleCenter)
  (igl-table-SetColumnAlignment IAcadTable3 0 2 acMiddleLeft)

  (setq ss (acet-list-to-ss (list (vlax-vla-object->ename IAcadTable1) (vlax-vla-object->ename IAcadTable2) (vlax-vla-object->ename IAcadTable3))))
  (igl-table-EndStandard ss t)
) ;_ end of defun


;;;=============================================================================

(prompt "... C:ARTS")
(princ)