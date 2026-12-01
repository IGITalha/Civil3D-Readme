;;;=============================================================================
;;; Integrated Geomatics Library - 2019-01-23
;;; by Don Grout - don@dgsoftware.ca - 403-660-5542
;;;=============================================================================

(vl-load-com)
(arxload "ctextapp.arx")
(if (not (arxload (strcat "O:/IGI/Cad Support/Visual LISP Development/DOSLib" (itoa (atoi (getvar "acadver"))) "x64.arx") nil)) (arxload (strcat "DOSLib" (itoa (atoi (getvar "acadver"))) "x64.arx")))


;;;=============================================================================
;;; Read contents of file and return list
;;; #File - File to read
;;; Alan J. Thompson, 11.11.09
;;; http://forums.augi.com/showthread.php?117203-open-and-read-text-file&p=1059721&viewfull=1#post1059721
(defun AT:ReadFile (#File / #List #File #Line)
  (and
    ;; set and open file for reading
    (setq #File (open (findfile #File) "R"))
    ;; each time you issue 'read-line' on a file, it will go to the next line,
    ;; so as long as it will allow me to read-line the file, it will define the value
    ;; to a variable...
    (while (setq #Line (read-line #File))
      ;; value set as #Line, now I'll append it to a list eg. (list "A" "B" "C")
      (setq #List (cons #Line #List))
    ) ;_ end of while
    ;; close file
    (close #File)
  ) ;_ end of and
  ;; since I have to append from the front, my list is in reverse, so I just rearrange it.
  (reverse #List)
) ;_ end of defun


;;;=============================================================================
;;; Converts a 3D list point to a variant point
;;; Returns a variant point
(defun igl-3d-point (pnt)
  (if (= (type pnt) 'LIST)
    (setq pnt (vlax-3d-point pnt))
  ) ;_ end of if
  pnt
) ;_ end of defun


;;;=============================================================================
;;; Add an Arc to the current space
;;; Returns IAcadArc object
(defun igl-add-Arc (IAcadSpace pntCenter nRadius angStart angEnd)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addArc IAcadSpace (igl-3d-point pntCenter) nRadius angStart angEnd)
) ;_ end of defun


;;;=============================================================================
;;; Adds an Arc Aligned Text to the current space
;;; http://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/entmaking-arcalignedtext/m-p/862955
;;; Returns an IATextObj object
;;; (vla-AddText object TextString InsertionPoint Height)
;;; (vla-AddArc Object Center Radius StartAngle EndAngle)
;;; nTextDir = 1 or 2
(defun igl-add-ArcText (IAcadSpace strContents nHeight nTextDir strTextStyle strTextFont pntCenter nRadius nStartAngle nEndAngle)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (entmake (list (cons 0 "ARCALIGNEDTEXT")
		 (cons 100 "AcDbEntity")
		 (cons 100 "AcDbArcAlignedText")
		 (cons 1 strContents)
		 (cons 2 strTextFont)
		 (cons 3 "")
		 (cons 7 strTextStyle)
		 (cons 10 pntCenter)
		 (cons 40 nRadius)
		 (cons 41 1.0)							; WidthFactor
		 (cons 42 nHeight)
		 (cons 43 0.095)						; CharSpacing
		 (cons 44 0.0)
		 (cons 45 0.0)
		 (cons 46 0.0)
		 (cons 50 nStartAngle)
		 (cons 51 nEndAngle)
		 (cons 70 0)
		 (cons 71 nTextDir)
		 (cons 72 1)
		 (cons 73 1)
		 (cons 74 0)
		 (cons 75 0)
		 (cons 76 0)
		 (cons 77 1)
		 (cons 78 0)
		 (cons 79 1)
		 (cons 90 256)
		 (cons 210 (list 0.0 0.0 1.0))
		 (cons 280 1)
		 (cons 330 (vlax-vla-object->ename IAcadSpace))
	   ) ;_ end of list
  ) ;_ end of entmake
  (vlax-ename->vla-object (entlast))
) ;_ end of defun


;;;=============================================================================
;;; Adds a border around the extents of a selection set
;;; Returns IAcadLWPolyline
(defun igl-add-Border (IAcadSpace ss nSpacing / lstExtents pntLL pntUR pntLR pntUL IAcadLWPolyline)
  (setq	lstExtents	(acet-geom-ss-extents ss T)
	pntLL		(nth 0 lstExtents)
	pntUR		(nth 1 lstExtents)
	pntLL		(acet-geom-vector-add pntLL (list (* -1 nSpacing) (* -1 nSpacing) 0.0))
	pntUR		(acet-geom-vector-add pntUR (list nSpacing nSpacing 0.0))
	pntLR		(list (nth 0 pntUR) (nth 1 pntLL) 0.0)
	pntUL		(list (nth 0 pntLL) (nth 1 pntUR) 0.0)
	IAcadLWPolyline	(igl-add-LightweightPolyline IAcadSpace (list pntLL pntLR pntUR pntUL))
  ) ;_ end of setq
  (vla-put-Closed IAcadLWPolyline :vlax-true)
  IAcadLWPolyline
) ;_ end of defun


;;;=============================================================================
;;; Add a Circle to the current space
;;; Returns IAcadCircle object
(defun igl-add-Circle (IAcadSpace pntCenter nRadius)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addCircle IAcadSpace (igl-3d-point pntCenter) nRadius)
) ;_ end of defun


;;;=============================================================================
;;; Add a Lightweight Polyline to the current space
;;; Returns IAcadLWPolyline object
;;; http://www.afralisp.net/archive/methods/list/addpolyline_method.htm
(defun igl-add-LightweightPolyline (IAcadSpace lstPoints / ptlist tmp myobj)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  ;; "dissolve" the points into atoms with append:
  (setq ptlist nil)
  (foreach pnt lstPoints
    (setq ptlist (append ptlist (list (nth 0 pnt) (nth 1 pnt))))
  ) ;_ end of foreach

  ;; If number of coordinates in point list is not
  ;; a multiple of 2 then a polyline can't be made.
  ;; If it's a multiple of 2 then put the point
  ;; list into an array and pass it on to vla-addPolyline:
  (if (= (rem (length ptlist) 2) 0)
    (progn
      (setq tmp (vlax-make-safearray vlax-vbDouble (cons 0 (- (length ptlist) 1))))
      (vlax-safearray-fill tmp ptlist)
      (setq myobj (vla-addLightweightPolyline IAcadSpace tmp))
    ) ;_ end of progn
    (princ "\nerror: Polyline could not be created")
  ) ;_ end of if

  myobj
) ;_ end of defun


;;;=============================================================================
;;; Add a Line to the current space
;;; Returns IAcadLine object
(defun igl-add-Line (IAcadSpace pntStart pntEnd)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addLine IAcadSpace (igl-3d-point pntStart) (igl-3d-point pntEnd))
) ;_ end of defun


;;;=============================================================================
;;; Add MText to the current space
;;; Returns IAcadMText object
(defun igl-add-MText (IAcadSpace pntInsertion nWidth strText)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addMText IAcadSpace (igl-3d-point pntInsertion) nWidth strText)
) ;_ end of defun


;;;=============================================================================
;;; Add a Polyline to the current space
;;; Returns IAcadPolyline object
;;; http://www.afralisp.net/archive/methods/list/addpolyline_method.htm
(defun igl-add-Polyline (IAcadSpace ptlist / tmp myobj)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  ;; "dissolve" the points into atoms with append:
  (setq ptlist (apply 'append ptlist))

  ;; If number of coordinates in point list is not
  ;; a multiple of 3 then a polyline can't be made.
  ;; If it's a multiple of 3 then put the point
  ;; list into an array and pass it on to vla-addPolyline:
  (if (= (rem (length ptlist) 3) 0)
    (progn
      (setq tmp (vlax-make-safearray vlax-vbDouble (cons 0 (- (length ptlist) 1))))
      (vlax-safearray-fill tmp ptlist)
      (setq myobj (vla-addPolyline IAcadSpace tmp))
    ) ;_ end of progn
    (princ "\nerror: Polyline could not be created")
  ) ;_ end of if

  myobj
) ;_ end of defun


;;;=============================================================================
;;; Add an Arc Aligned Text or regular Text to a polyline
;;; Regular text goes on the line segments while arc aligned text goes on the arcs
;;; Returns IATextObj or IAcadText
(defun igl-add-Polyline-ArcText	(IAcadLWPolyline	     strLineText   strArcText	 nTextHeight   nTextOffset   nTextArcAngle /		 IATextObj     IAcadText     grr
				 pntCursor     pntOnPoly     paramIdx	   nBulge	 bulgePnt1     bulgePnt2     pntText	   nAngle	 bulgeCen      bulgeRad	     nAngleMid
				 nAngleSta     nAngleEnd
				) ;_ end of IAcadLWPolyline
  (prompt "\nSpecify text location: ")

  (setq	IATextObj nil
	IAcadText nil
  ) ;_ end of setq

  (while (= (nth 0 (setq grr (grread t))) 5)
    (setq pntCursor (trans (nth 1 grr) 1 0)
	  pntOnPoly (vlax-curve-GetClosestPointTo IAcadLWPolyline pntCursor)
	  paramIdx  (fix (vlax-curve-getParamAtPoint IAcadLWPolyline pntOnPoly))
	  nBulge    (vla-GetBulge IAcadLWPolyline paramIdx)
	  bulgePnt1 (vlax-curve-getPointAtParam IAcadLWPolyline paramIdx)
	  bulgePnt2 (vlax-curve-getPointAtParam IAcadLWPolyline (1+ paramIdx))
    ) ;_ end of setq

    (if	(equal nBulge 0.0 0.0001)						; fuzz
      (progn									; place text on line
	(if (/= IATextObj nil)
	  (progn
	    (vla-delete IATextObj)
	    (setq IATextObj nil)
	  ) ;_ end of progn
	) ;_ end of if

	(setq pntText (polar pntOnPoly (angle pntOnPoly pntCursor) (+ (/ nTextHeight 2.0) nTextOffset)))

	(if (= IAcadText nil)
	  (progn
	    (setq IAcadText (igl-add-Text nil strLineText pntText nTextHeight))
	    (vla-put-Alignment IAcadText acAlignmentMiddle)
	  ) ;_ end of progn
	) ;_ end of if

	(igl-put-TextAlignmentPoint IAcadText pntText)

	(setq nAngle (angle bulgePnt1 bulgePnt2))				; rotate the text so it matches the line and is always up
	(if (and (> nAngle (acet-dtor 90.1)) (< nAngle (acet-dtor 270.1)))
	  (setq nAngle (+ nAngle (acet-dtor 180.0)))
	) ;_ end of if
	(vla-put-Rotation IAcadText nAngle)
      ) ;_ end of progn
      (progn									; place arc text on arc
	(if (/= IAcadText nil)
	  (progn
	    (vla-delete IAcadText)
	    (setq IAcadText nil)
	  ) ;_ end of progn
	) ;_ end of if

	(setq bulgeCen (LM:bulgecentre bulgePnt1 bulgePnt2 nBulge))
	(setq bulgeRad (LM:bulgeradius bulgePnt1 bulgePnt2 nBulge))

	(if (= IATextObj nil)
	  (setq IATextObj (igl-add-ArcText nil strArcText nTextHeight 1 "IGI Standard" "Arial" bulgeCen bulgeRad 0.0 pi))
	) ;_ end of if

	(igl-put-Center IATextObj bulgeCen)

	(setq nAngleMid	(acet-rtod (angle bulgeCen pntOnPoly))
	      nAngleSta	(- nAngleMid (/ nTextArcAngle 2.0))
	      nAngleEnd	(+ nAngleSta nTextArcAngle)
	) ;_ end of setq

	(vla-put-StartAngle IATextObj nAngleSta)
	(vla-put-EndAngle IATextObj nAngleEnd)

	(if (<= nAngleMid 180.0)						; switch the direction so the text is always up
	  (igl-put-ArcTextDir IATextObj 1)
	  (igl-put-ArcTextDir IATextObj 2)
	) ;_ end of if

	(if (>= (distance bulgeCen pntCursor) bulgeRad)
	  (vlax-put IATextObj 'ArcOffset nTextOffset)
	  (vlax-put IATextObj 'ArcOffset (- 0.0 nTextHeight nTextOffset))
	) ;_ end of if
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of while

  (if (/= IATextObj nil)
    IATextObj
    IAcadText
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Add a Table to the current space
;;; Returns IAcadTable object
(defun igl-add-Table (IAcadSpace pntInsertion nNumRows nNumColumns nRowHeight nColWidth)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addTable IAcadSpace (igl-3d-point pntInsertion) nNumRows nNumColumns nRowHeight nColWidth)
) ;_ end of defun


;;;=============================================================================
;;; Add Text to the current space
;;; Returns IAcadText object
(defun igl-add-Text (IAcadSpace strText pntInsertion nHeight)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addText IAcadSpace strText (igl-3d-point pntInsertion) nHeight)
) ;_ end of defun


;;;=============================================================================
;;; Adds a wipeout around the extents of a selection set
;;; Returns IAcadWipeout
(defun igl-add-Wipeout (ss / lstExtents pntLL pntUR pntLR pntUL strCLayer entWipeout)
  (setq	lstExtents	(acet-geom-ss-extents ss T)
	pntLL		(nth 0 lstExtents)
	pntUR		(nth 1 lstExtents)
	pntLR		(list (nth 0 pntUR) (nth 1 pntLL) 0.0)
	pntUL		(list (nth 0 pntLL) (nth 1 pntUR) 0.0)
  ) ;_ end of setq

  (setvar "CMDECHO" 0)
  (setq strCLayer (igl-Set-Layer "Wipeout"))
  (command "_.WIPEOUT" "_NONE" pntLL "_NONE" pntUL "_NONE" pntUR "_NONE" pntLR "")
  (setq entWipeout (entlast))
  (command "_.DRAWORDER" entWipeout "" "_UNDER" ss "")
  (igl-Set-Layer strCLayer)

  (vlax-ename->vla-object entWipeout)
) ;_ end of defun


;;;=============================================================================
;;; Add an Xline to the current space
;;; Returns IAcadXline object
(defun igl-add-Xline (IAcadSpace pnt1 pnt2)
  (if (= IAcadSpace nil) (setq IAcadSpace (igl-get-CurrentSpace)))
  (vla-addXline IAcadSpace (igl-3d-point pnt1) (igl-3d-point pnt2))
) ;_ end of defun


;;;=============================================================================
;;; Displays the alert and exits the command
(defun igl-alert-exit (msg)
  (alert msg)
  (command "_.UNDO" "_END")
  (exit)
) ;_ end of defun


;;;=============================================================================
;;; Compare 2 angles to see if they are equal within the fuzz range
;;; This includes test like (angle 1 && angle 359) == true
(defun igl-angle-equal (ang1 ang2 angFuzz / bAngEq)
  (setq bAngEq (<= (abs (- ang1 ang2)) angFuzz))
  (if (not bAngEq)
    (progn
      (setq bAngEq (<= (abs (- (+ ang1 pi pi) ang2)) angFuzz))
      (if (not bAngEq)
	(setq bAngEq (<= (abs (- ang1 (+ ang2 pi pi))) angFuzz))
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if
  bAngEq
) ;_ end of defun


;;;=============================================================================
;;; Converts hectares to acres
;;; Returns acres
(defun igl-convert-ha->ac (nHectares / nAcres)
  (setq nAcres (* nHectares 2.4710538146717))
) ;_ end of defun


;;;=============================================================================
;;; Create an AcCmColor using an index
(defun igl-CreateAcCmColorIndex	(nColorIndex / IAcadAcCmColor)
  (setq IAcadAcCmColor (vlax-create-object (strcat "AutoCAD.AcCmColor." (itoa (atoi (getvar "ACADVER"))))))
  (vla-put-colorMethod IAcadAcCmColor acColorMethodByRGB)
  (vla-put-colorIndex IAcadAcCmColor nColorIndex)
  IAcadAcCmColor
) ;_ end of defun


;;;=============================================================================
;;; Adds delta distances to a point
;;; Returns a point
(defun igl-delta (pnt x y z)
  (list (+ (nth 0 pnt) x) (+ (nth 1 pnt) y) (+ (nth 2 pnt) z))
) ;_ end of defun


;;;=============================================================================
;;; Returns the 2D distance between two points, stripping out the z coordinate
(defun igl-distance-2d (pnt1 pnt2)
  (setq	pnt1 (list (nth 0 pnt1) (nth 1 pnt1))
	pnt2 (list (nth 0 pnt2) (nth 1 pnt2))
  ) ;_ end of setq
  (distance pnt1 pnt2)
) ;_ end of defun


;;;=============================================================================
;;; Fix the stupidity of having some lines as polylines and some as regular lines
(defun igl-ExplodeQuarterPolylines (/ ss ename)
  (if (setq ss (ssget "X"
		      '((0 . "*POLYLINE")
			(8 . "Fabric-Section,Fabric-Quarter,Fabric-Unsurveyed Section,Dids-Section Surveyed,Dids-Quarter,Dids-Section Unsurveyed")
		       )
	       ) ;_ end of ssget
      ) ;_ end of setq
    (foreach ename (acet-ss-to-list ss) (command "_.EXPLODE" ename))
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; http://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/get-a-point-perpendicular-between-2-other-points/m-p/830923
;;; Calculate the point that is:
;;; 1. On the infinite line defined by P1 and P2 AND
;;; 2. Closest to point P3.
;;; The calling routine should ensure that P1 and P2 are not coincident
;;; and P3 is not on the P1-P2 line
;;; Returns nil if P1 and P2 are the same point
(defun igl-FindPerpPoint (P1 P2 P3 / X1 X2 X3 Y1 Y2 Y3 Z1 Z2 Z3 T4)
  (if (> (distance P1 P2) 0.000001)
    (progn
      (setq X1 (car P1)
	    X2 (car P2)
	    X3 (car P3)
	    Y1 (cadr P1)
	    Y2 (cadr P2)
	    Y3 (cadr P3)
	    Z1 (caddr P1)
	    Z2 (caddr P2)
	    Z3 (caddr P3)
	    ;; Specify the line as three equations (one each for X, Y, and
	    ;; Z) that are only functions of a parameter T, and let T=0 at
	    ;; P1 and T=1 at P2. Write the equation for the distance from
	    ;; P3 to any point on the line as a function of T, differentiate
	    ;; with respect to T, and set the result equal to zero. This
	    ;; gives the parameter T4 of the point closest to P3:
	    T4 (/ (+ (* (- X2 X1) (- X3 X1))
		     (* (- Y2 Y1) (- Y3 Y1))
		     (* (- Z2 Z1) (- Z3 Z1))
		  ) ;_ end of +
		  (+ (* (- X2 X1) (- X2 X1))
		     (* (- Y2 Y1) (- Y2 Y1))
		     (* (- Z2 Z1) (- Z2 Z1))
		  ) ;_ end of +
	       ) ;_ end of /
      ) ;_ end of setq

      ;; And the coordinates of the point are:
      (list (+ X1 (* T4 (- X2 X1)))
	    (+ Y1 (* T4 (- Y2 Y1)))
	    (+ Z1 (* T4 (- Z2 Z1)))
      ) ;_ end of list
    ) ;_ end of progn
    nil
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Gets the radius of Arc Aligned Text
;;; Note that the radius property is screwed up so use this to get it
;;; Returns double
(defun igl-get-ArcTextRadius (IATextObj / entData)
  (setq entData (entget (vlax-vla-object->ename IATextObj)))
  (cdr (assoc 40 entData))
) ;_ end of defun


;;;=============================================================================
;;; Get the Center point of an IAcadObj
(defun igl-get-Center (IAcadObj)
  (vlax-get IAcadObj 'Center)
) ;_ end of defun


;;;=============================================================================
;;; This function retreives the Combined Scale Factor which is stored in the Drawing Custom Properties
;;; return the CSF
(defun igl-get-combined-scale-factor (/ acadObject acadDocument dProps CSF)
  (setq acadObject (vlax-get-acad-object))					;get the AutoCAD object
  (setq acadDocument (vla-get-ActiveDocument acadObject))			;get the active drawing
  (setq dProps (vlax-get-Property acadDocument 'SummaryInfo))			;Get the SummaryInfo
  (vla-getCustomByKey dProps "CSF" 'CSF)					;get the value of the custom property "CSF" and store in CSF
  (setq CSF (atof CSF))								;convert the string CSF into a real number

  (if (/= (rtos CSF 2 5) (rtos (getvar "USERR1") 2 5))
    (alert
      (strcat "CSF set in the drawing properties\ndoesn't match setting in CSFSHOW\n"
	      "\nDwg props: "
	      (igl-rtos CSF 2 16)
	      "\nCSF Show:   "
	      (igl-rtos (getvar "USERR1") 2 16)
      ) ;_ end of strcat
    ) ;_ end of alert
  ) ;_ end of if

  (getvar "USERR1")
) ;_ end of defun


;;;=============================================================================
;;; Get the Coordinates point of an IAcadObj
(defun igl-get-Coordinates (IAcadObj)
  (vlax-get IAcadObj 'Coordinates)
) ;_ end of defun


;;;=============================================================================
;;; Gets the current IAcadSpace object
;;; Returns either IAcadPaperSpace or IAcadModelSpace
(defun igl-get-CurrentSpace ()
  (if (igl-InPaperspace)
    (igl-get-PaperSpace)
    (igl-get-ModelSpace)
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Get the EndPoint of an IAcadObj
(defun igl-get-EndPoint (IAcadObj)
  (vlax-get IAcadObj 'EndPoint)
) ;_ end of defun


;;;=============================================================================
;;; Gets the entity names in a group
;;; Returns list of entities
;;; https://knowledge.autodesk.com/search-result/caas/CloudHelp/cloudhelp/2015/ENU/AutoCAD-AutoLISP/files/GUID-74E761F9-08B1-4690-ADA0-396BC9431729-htm.html
(defun igl-get-GroupEntities (strGroupName / objdict grpdict group1 lstItem lstEntities)
  (setq objdict (namedobjdict))
  (setq grpdict (dictsearch objdict "ACAD_GROUP"))
  (setq group1 (dictsearch (cdar grpdict) strGroupName))

  (while (setq lstItem (assoc 340 group1))
    (setq lstEntities (append lstEntities (list (cdr lstItem))))
    (setq group1 (vl-remove lstItem group1))
  ) ;_ end of while

  lstEntities
) ;_ end of defun


;;;=============================================================================
;;; Get the InsertionPoint of an IAcadObj
(defun igl-get-InsertionPoint (IAcadObj)
  (vlax-get IAcadObj 'InsertionPoint)
) ;_ end of defun


;;;=============================================================================
;;; Gets the modelspace object
;;; Returns IAcadModelSpace
(defun igl-get-ModelSpace ()
  (vla-get-ModelSpace (vla-get-ActiveDocument (vlax-get-Acad-Object)))
) ;_ end of defun


;;;=============================================================================
;;; Gets the paperspace object
;;; Returns IAcadPaperSpace
(defun igl-get-PaperSpace ()
  (vla-get-PaperSpace (vla-get-ActiveDocument (vlax-get-Acad-Object)))
) ;_ end of defun


;;;=============================================================================
;;; Get the StartPoint of an IAcadObj
(defun igl-get-StartPoint (IAcadObj)
  (vlax-get IAcadObj 'StartPoint)
) ;_ end of defun


;;;=============================================================================
;;; http://www.autolisp.com/forum/autocad/autolisp/286-end-points-of-a-chosen-segment-of-a-polyline
;;; (igl-getverts (entsel "\nPick polyline segment: "))
;;; updated to also work with lines
;;; Returns list of 2 points
(defun igl-getverts (EPick / PtPick Ename VlObj PtOnObj DistPick DistV1 PtV1 VNum DistFlag DistV2 PtV2)
  (setq PtPick (cadr Epick))
  (setq Ename (car Epick))
  (setq VlObj (vlax-ename->vla-object Ename))
  (if (= (vla-get-ObjectName VlObj) "AcDbLine")
    (setq PtV1 (vlax-get VlObj 'StartPoint)
	  PtV2 (vlax-get VlObj 'EndPoint)
    ) ;_ end of setq
    (progn
      (setq PtOnObj (vlax-curve-getClosestPointTo VlObj PtPick))
      (setq DistPick (vlax-curve-getDistatPoint VlObj PtOnObj))
      (setq DistV1 0.0)
      (setq PtV1 (vlax-curve-getPointatparam vlObj 0))
      (setq VNum 1.0)
      (setq DistFlag T)
      (while DistFlag
	(setq DistV2 (vlax-curve-getDistatParam VlObj Vnum))
	(setq PtV2 (vlax-curve-getPointatParam VlObj Vnum))
	(if (> DistV2 DistPick)
	  (setq DistFlag nil)
	  (setq	Vnum (+ 1 Vnum)
		PtV1 PtV2
	  ) ;_ end of setq
	) ;_ end of if
      ) ;_ end of while
    ) ;_ end of progn
  ) ;_ end of if
  (list PtV1 PtV2)
) ;_ end of defun


;;;=============================================================================
;;; Convert hectares to string with rounding based on number of hectares
;;; 0.001 to 0.999 -> show to 0.001
;;; 1.00 to 9.99 -> show to 0.01
;;; 10.0 and higher -> show to 0.1
;;; Returns string
(defun igl-hectares->str (nHectares)
  (cond	((< nHectares 1.0) (igl-rtos nHectares 2 3))
	((and (>= nHectares 1.0) (< nHectares 10.0)) (igl-rtos nHectares 2 2))
	(t (igl-rtos nHectares 2 1))
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; Mark Propst - 11-18-2003 07:39 AM
;;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/paperspace-modelspace/m-p/867363
(defun igl-InPaperspace ()
  (and (= 0 (vla-get-ActiveSpace (vla-get-ActiveDocument (vla-get-Application (vlax-get-Acad-Object)))))
       (= 1 (caar (vports)))
  ) ;_ end of and
) ;_ end of defun

;;;-----------------------------------------------------------------------------

(defun igl-InModelspace ()
  (= 1 (vla-get-ActiveSpace (vla-get-ActiveDocument (vla-get-Application (vlax-get-Acad-Object)))))
) ;_ end of defun

;;;-----------------------------------------------------------------------------

(defun igl-InFloatingModelspace ()
  (and (= 0 (vla-get-ActiveSpace (vla-get-ActiveDocument (vla-get-Application (vlax-get-Acad-Object)))))
       (/= 1 (caar (vports)))
  ) ;_ end of and
) ;_ end of defun


;;;=============================================================================
;;; Inters between 2 IAcadLines
;;; Returns 3d point or nil if no intersection
(defun igl-inters-line-line (IAcadLine1 IAcadLine2)
  (inters (igl-get-StartPoint IAcadLine1)
	  (igl-get-EndPoint IAcadLine1)
	  (igl-get-StartPoint IAcadLine2)
	  (igl-get-EndPoint IAcadLine2)
	  nil
  ) ;_ end of inters
) ;_ end of defun


;;;=============================================================================
;;; Inters between list of points (ie. igl-getverts) and IAcadLine
;;; Returns 3d point or nil if no intersection
(defun igl-inters-verts-line (lstVerts IAcadLine)
  (inters (nth 0 lstVerts)
	  (nth 1 lstVerts)
	  (igl-get-StartPoint IAcadLine)
	  (igl-get-EndPoint IAcadLine)
	  nil
  ) ;_ end of inters
) ;_ end of defun


;;;=============================================================================
;;; Inters between 2 lists of points (ie. igl-getverts)
;;; Returns 3d point or nil if no intersection
(defun igl-inters-verts-verts (lstVerts1 lstVerts2)
  (inters (nth 0 lstVerts1)
	  (nth 1 lstVerts1)
	  (nth 0 lstVerts2)
	  (nth 1 lstVerts2)
	  nil
  ) ;_ end of inters
) ;_ end of defun


;;;=============================================================================
;;; return t or nil depending on if the pnt is above or below of IAcadXlineH or verts
(defun igl-is-above (pnt IAcadXlineH / nAngle)
  (setq nAngle (acet-rtod (angle pnt (vlax-curve-getClosestPointTo IAcadXlineH pnt))))
  (if (< nAngle 180.0)
    nil
    t
  ) ;_ end of if
) ;_ end of defun

(defun igl-is-below (pnt IAcadXlineH) (not (igl-is-above pnt IAcadXlineH)))

(defun igl-is-above-verts (pnt lstVerts / nAngle)
  (setq nAngle (acet-rtod (angle pnt (igl-FindPerpPoint (nth 0 lstVerts) (nth 1 lstVerts) pnt))))
  (if (< nAngle 180.0)
    nil
    t
  ) ;_ end of if
) ;_ end of defun

(defun igl-is-below-verts (pnt lstVerts) (not (igl-is-above-verts pnt lstVerts)))


;;;=============================================================================
;;; return t or nil depending on if the pnt is to the right or left of IAcadXlineV or verts
(defun igl-is-rightof (pnt IAcadXlineV / nAngle)
  (setq nAngle (acet-rtod (angle pnt (vlax-curve-getClosestPointTo IAcadXlineV pnt))))
  (if (or (< nAngle 90.0) (> nAngle 270.0))
    nil
    t
  ) ;_ end of if
) ;_ end of defun

(defun igl-is-leftof (pnt IAcadXlineV) (not (igl-is-rightof pnt IAcadXlineV)))

(defun igl-is-rightof-verts (pnt lstVerts / nAngle)
  (setq nAngle (acet-rtod (angle pnt (igl-FindPerpPoint (nth 0 lstVerts) (nth 1 lstVerts) pnt))))
  (if (or (< nAngle 90.0) (> nAngle 270.0))
    nil
    t
  ) ;_ end of if
) ;_ end of defun

(defun igl-is-leftof-verts (pnt lstVerts) (not (igl-is-rightof-verts pnt lstVerts)))


;;;=============================================================================
;;; Convert list of points to variant
;;; Tony Tanzillo - 02-24-2000 11:34 AM
;;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/safearray/m-p/857348
(defun igl-list->coords (pointlist)
  (vlax-make-variant
    (vlax-safearray-fill
      (vlax-make-safearray vlax-vbdouble (cons 0 (1- (* (length (car pointlist)) (length pointlist)))))
      (apply 'append pointlist)
    ) ;_ end of vlax-safearray-fill
  ) ;_ end of vlax-make-variant
) ;_ end of defun


;;;=============================================================================
;;; Rounds a number to specified number of decimals
;;; Returns number
(defun igl-math-round (num dec)
  (setq str (rtos num 2 dec))
  (atof str)
) ;_ end of defun


;;;=============================================================================
;;; Simple geometric utility to get the midpoint between 2 points
(defun igl-midpoint (pt1 pt2)
  (list	(/ (+ (car pt1) (car pt2)) 2.0)
	(/ (+ (cadr pt1) (cadr pt2)) 2.0)
	(/ (+ (caddr pt1) (caddr pt2)) 2.0)
  ) ;_ end of list
) ;_ end of defun


;;;=============================================================================
;;; These functions are deprecated. Please use the (igl-add-*) functions
(defun igl-model-addArc	(pntCenter nRadius angStart angEnd)
  (igl-add-Arc (igl-get-ModelSpace) pntCenter nRadius angStart angEnd)
) ;_ end of defun
(defun igl-model-addArcText (strContents nHeight nTextDir strTextStyle strTextFont pntCenter nRadius nStartAngle nEndAngle)
  (igl-add-ArcText (igl-get-ModelSpace) strContents nHeight nTextDir strTextStyle strTextFont pntCenter nRadius nStartAngle nEndAngle)
) ;_ end of defun
(defun igl-model-addCircle (pntCenter nRadius)
  (igl-add-Circle (igl-get-ModelSpace) pntCenter nRadius)
) ;_ end of defun
(defun igl-model-addLightweightPolyline (lstPoints)
  (igl-add-LightweightPolyline (igl-get-ModelSpace) lstPoints)
) ;_ end of defun
(defun igl-model-addLine (pntStart pntEnd)
  (igl-add-Line (igl-get-ModelSpace) pntStart pntEnd)
) ;_ end of defun
(defun igl-model-addMText (pntInsertion nWidth strText)
  (igl-add-MText (igl-get-ModelSpace) pntInsertion nWidth strText)
) ;_ end of defun
(defun igl-model-addPolyline (ptlist)
  (igl-add-Polyline (igl-get-ModelSpace) ptlist)
) ;_ end of defun
(defun igl-model-addText (strText pntInsertion nHeight)
  (igl-add-Text (igl-get-ModelSpace) strText pntInsertion nHeight)
) ;_ end of defun
(defun igl-model-addXline (pnt1 pnt2)
  (igl-add-Xline (igl-get-ModelSpace) pnt1 pnt2)
) ;_ end of defun


;;;=============================================================================
;;; Offsets a geometric line
;;; Returns the list of points of the offset line
(defun igl-offset-line (lstLinePnts pntSide nDist / pntPerp angPerp pntOff1 pntOff2)
  (setq	pntPerp	(igl-FindPerpPoint (nth 0 lstLinePnts) (nth 1 lstLinePnts) pntSide)
	angPerp	(angle pntPerp pntSide)
	pntOff1 (polar (nth 0 lstLinePnts) angPerp nDist)
	pntOff2 (polar (nth 1 lstLinePnts) angPerp nDist)
  ) ;_ end of setq

  (list pntOff1 pntOff2)
) ;_ end of defun


;;;=============================================================================
;;; Offsets the polyline outwards by the distance
;;; Returns new IAcadLWPolyline
(defun igl-offset-polyline-outwards (IAcadLWPolyline nDistance / pntOnPoly)
  (setq pntOnPoly (vlax-safearray->list (vlax-variant-value (vla-get-Coordinate IAcadLWPolyline 0))))
  (setvar "HIGHLIGHT" 0)
  (command "_.OFFSET"
	   nDistance
	   (vlax-vla-object->ename IAcadLWPolyline)
	   "_NONE"
	   (polar pntOnPoly 0.0 (vla-get-Length IAcadLWPolyline))		; to get an exterior point, take a point on the poly and offset the length of the poly
	   ""
  ) ;_ end of command
  (setvar "HIGHLIGHT" 1)

  (vlax-ename->vla-object (entlast))
) ;_ end of defun


;;;=============================================================================
;;; Get the closer of the point perpendicular to a line or the endpoint of the line
;;; Returns a point
(defun igl-PointClosestToLineSegment (pntChk pntSeg1 pntSeg2 / pntPerp nDist1 nDist2 pntClosest)
  (setq	pntPerp	(igl-FindPerpPoint pntSeg1 pntSeg2 pntChk)
	nDist1	(distance pntPerp pntSeg1)
	nDist2	(distance pntPerp pntSeg2)
  ) ;_ end of setq

  (if (equal (+ nDist1 nDist2) (distance pntSeg1 pntSeg2) 0.000001)		; apply fuzz
    (setq pntClosest pntPerp)
    (progn
      (if (< nDist1 nDist2)
	(setq pntClosest pntSeg1)
	(setq pntClosest pntSeg2)
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if

  pntClosest
) ;_ end of defun


;;;=============================================================================
;;; Returns the index of the first list item that passes the test function
;;; Returns index if found or nil if not found
(defun igl-position-if (predicate-function lst / lstMember nIndex)
  (setq lstMember (vl-member-if predicate-function lst))
  (if lstMember
    (setq nIndex (- (length lst) (length lstMember)))
  ) ;_ end of if

  nIndex
) ;_ end of defun


;;;=============================================================================
;;; Sets the text direction of Arc Aligned Text
;;; nTextDir = 1 or 2
(defun igl-put-ArcTextDir (IATextObj nTextDir / entData)
  (setq entData (entget (vlax-vla-object->ename IATextObj)))
  (if (/= (cdr (assoc 71 entData)) nTextDir)
    (progn
      (setq entData (subst (cons 71 nTextDir) (assoc 71 entData) entData))
      (entmod entData)
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Sets the radius of Arc Aligned Text
;;; Note that the radius property is screwed up so use this to set it
(defun igl-put-ArcTextRadius (IATextObj nRadius / entData)
  (setq entData (entget (vlax-vla-object->ename IATextObj)))
  (if (/= (cdr (assoc 40 entData)) nRadius)
    (progn
      (setq entData (subst (cons 40 nRadius) (assoc 40 entData) entData))
      (entmod entData)
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Put the Center point to an IAcadObj
(defun igl-put-Center (IAcadObj pnt)
  (vla-put-Center IAcadObj (igl-3d-point pnt))
) ;_ end of defun


;;;=============================================================================
;;; Put the ColorIndex to an IAcadObj
(defun igl-put-ColorIndex (IAcadObj idx / IAcadAcCmColor)
  (setq IAcadAcCmColor (vla-get-TrueColor IAcadObj))
  (vla-put-ColorIndex IAcadAcCmColor idx)
  (vla-put-TrueColor IAcadObj IAcadAcCmColor)
) ;_ end of defun


;;;=============================================================================
;;; Put the EndPoint to an IAcadObj
(defun igl-put-EndPoint (IAcadObj pnt)
  (vla-put-EndPoint IAcadObj (igl-3d-point pnt))
) ;_ end of defun


;;;=============================================================================
;;; Put the InsertionPoint to an IAcadObj
(defun igl-put-InsertionPoint (IAcadObj pnt)
  (vla-put-InsertionPoint IAcadObj (igl-3d-point pnt))
) ;_ end of defun


;;;=============================================================================
;;; Put the StartPoint to an IAcadObj
(defun igl-put-StartPoint (IAcadObj pnt)
  (vla-put-StartPoint IAcadObj (igl-3d-point pnt))
) ;_ end of defun


;;;=============================================================================
;;; Put the TextAlignmentPoint to an IAcadObj
(defun igl-put-TextAlignmentPoint (IAcadObj pnt)
  (vla-put-TextAlignmentPoint IAcadObj (igl-3d-point pnt))
) ;_ end of defun


;;;=============================================================================
;;; Put the text string to an IAcadObj
;;; Use this to fix the bug where mtext with fields can't be properly set
(defun igl-put-TextString (IAcadObj strText)
  (vla-put-TextString IAcadObj "")						; first clear out bug with fields
  (vla-put-TextString IAcadObj strText)
) ;_ end of defun


;;;=============================================================================
;;; Converts a number into a string with commas keeping the decimal zeros
;;; John Uhden - 11-20-2004 02:16 PM
;;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/adding-commas-to-number-string/m-p/1188671
(defun igl-rtoc (N Prec / Sign Str i j)
  (setq	Prec (max 0 Prec)
	Sign (if (minusp N)
	       "-"
	       ""
	     ) ;_ end of if
	Str  (igl-rtos (abs N) 2 Prec)
	i    (vl-string-search "." Str)
  ) ;_ end of setq
  (if (not i)
    (setq i (strlen Str))
  ) ;_ end of if
  (setq j i)
  (if (zerop (setq i (rem i 3)))
    (setq i 3)
  ) ;_ end of if
  (while (< i j)
    (setq Str (strcat (substr Str 1 i) "," (substr Str (1+ i)))
	  i   (+ i 4)
	  j   (1+ j)
    ) ;_ end of setq
  ) ;_ end of while
  (strcat Sign Str)
) ;_ end of defun


;;;=============================================================================
;;; Converts a number into a string keeping the decimal zeros
(defun igl-rtos (number mode precision / dimzin strNum)
  (igl-rtos-dimzin number mode precision 0)
) ;_ end of defun


;;;=============================================================================
;;; Converts a number into a string with dimzin control
(defun igl-rtos-dimzin (number mode precision dimzin / oldDimZin strNum)
  (setq oldDimZin (igl-setvar "DIMZIN" dimzin))
  (setq strNum (rtos number mode precision))
  (setvar "DIMZIN" oldDimZin)
  strNum
) ;_ end of defun


;;;=============================================================================
;;; Set grouping to either on or off
;;; Returns the current pickstyle
(defun igl-set-Grouping	(bOnOff / nPickStyle)
  (setq nPickStyle (getvar "PICKSTYLE"))

  (if (= bOnOff t)
    (if	(or (= nPickStyle 0) (= nPickStyle 2))
      (setq nPickStyle (1+ nPickStyle))
    ) ;_ end of if
    (if	(or (= nPickStyle 1) (= nPickStyle 3))
      (setq nPickStyle (1- nPickStyle))
    ) ;_ end of if
  ) ;_ end of if

  (setvar "PICKSTYLE" nPickStyle)
) ;_ end of defun


;;;=============================================================================
;;; Sets the current layer returning the original layer
;;; Returns old layer name
(defun igl-set-Layer (strName / strCLayer)
  (setvar "CMDECHO" 0)
  (setq strCLayer (getvar "CLAYER"))
  (command "_.LAYER" "_MAKE" strName "")
  strCLayer
) ;_ end of defun


;;;=============================================================================
;;; Sets the linetype of a layer returning the original linetype
;;; Returns old linetype name
(defun igl-set-Layer-Linetype (strLayer strLinetype / IAcadLayers IAcadLayer strOldLtype)
  (setq IAcadLayers (vla-get-Layers (vla-get-ActiveDocument (vlax-get-Acad-Object))))
  (setq IAcadLayer (vl-catch-all-apply 'vla-Item (list IAcadLayers strLayer)))
  (if (vl-catch-all-error-p IAcadLayer)
    strLinetype
    (progn
      (setq strOldLtype (vla-get-Linetype IAcadLayer))
      (vla-put-Linetype IAcadLayer strLinetype)
      strOldLtype
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Sets a system variable to a newvalue returning the original value
;;; Returns the old value
(defun igl-setvar (strName newvalue / oldvalue)
  (setq oldvalue (getvar strName))
  (setvar strName newvalue)
  oldvalue
) ;_ end of defun


;;;=============================================================================
;;; Drag a selection set to change location
;;; Returns new moved point
(defun igl-ss-drag-move	(ss pntBase strPrompt / nOrthoMode pntMoved)
  (setq nOrthoMode (igl-setvar "ORTHOMODE" 0))
  (setq pntMoved (acet-ss-drag-move ss pntBase strPrompt))
  (command "_.MOVE" ss "" "_NONE" pntBase "_NONE" pntMoved)
  (igl-setvar "ORTHOMODE" nOrthoMode)
  pntMoved
) ;_ end of defun


;;;=============================================================================
;;; Filters a selection set by dynamic block names
;;; Returns the filtered selection set or nil if empty
(defun igl-ss-filter-dynblock (ss strName / ename IAcadBlockRef lstDynBlks)
  (foreach ename (acet-ss-to-list ss)
    (if	(and (setq IAcadBlockRef (vlax-ename->vla-object ename))
	     (acet-str-equal (vla-get-ObjectName IAcadBlockRef) "AcDbBlockReference")
	     (acet-str-equal (vla-get-EffectiveName IAcadBlockRef) strName)
	) ;_ end of and
      (setq lstDynBlks (append lstDynBlks (list ename)))
    ) ;_ end of if
  ) ;_ end of foreach
  (acet-list-to-ss lstDynBlks)
) ;_ end of defun


;;;=============================================================================
;;; Searches radial outwards from point to select objects
;;; Returns selection set or nil if nothing was found
(defun igl-ssget-radial	(pntPick nRadiusStart nRadiusInc nRadiusMax ssFilter / ss ssPntLL ssPntUR)
  (setq ssRadius nRadiusStart)
  (while (and (<= ssRadius nRadiusMax)
	      (not ss)
	 ) ;_ end of and
    (setq ssPntLL (polar pntPick (acet-dtor 225.0) ssRadius)
	  ssPntUR (polar pntPick (acet-dtor 45.0) ssRadius)
	  ss	  (ssget "_C" ssPntLL ssPntUR ssFilter)
    ) ;_ end of setq

    (setq ssRadius (+ ssRadius nRadiusInc))
  ) ;_ end of while
  ss
) ;_ end of defun


;;;=============================================================================
;;; Adds characters to the left until the string is the specified length
(defun igl-str-PadLeft (string nTotalLength strPaddingChar)
  (while (< (strlen string) nTotalLength)
    (setq string (strcat strPaddingChar string))
  ) ;_ end of while
  string
) ;_ end of defun


;;;=============================================================================
;;; Switches you to paper space, asking which tab to switch to
(defun igl-SwitchToPaperSpace (/ lstLayouts strCTab)
  (if (igl-InModelspace)
    (progn
      (setq lstLayouts (layoutlist))
      (if (= (length lstLayouts) 1)
	(setvar "CTAB" (nth 0 lstLayouts))
	(if (setq strCTab (dos_listbox "" "Select paper space tab" (append (list "<Previous>") lstLayouts)))
	  (if (acet-str-equal strCTab "<Previous>")
	    (setvar "TILEMODE" 0)
	    (setvar "CTAB" strCTab)
	  ) ;_ end of if
	  (progn
	    (command "_.UNDO" "_END")
	    (exit)
	  ) ;_ end of progn
	) ;_ end of if
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if

  (if (igl-InFloatingModelspace)
    (progn
      (setvar "CMDECHO" 0)
      (command "_.PSPACE")
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Adds in a standard table
;;; A negative column width fixes the width whereas a positive width will be adjusted to fit
;;; Returns IAcadTable
(defun igl-table-AddStandard (pntInsertion lstTableData lstColWidths / strCLayer IAcadTable nRow nCol lstTableRow strData)
  (setq	strCLayer  (igl-Set-Layer "Titleblock")
	IAcadTable (igl-add-Table
		     nil
		     pntInsertion
		     (length lstTableData)
		     (length lstColWidths)
		     4.0
		     (abs (nth 0 lstColWidths))
		   ) ;_ end of igl-add-Table
	strCLayer  (igl-Set-Layer strCLayer)
  ) ;_ end of setq
  (vla-put-StyleName IAcadTable "Standard")

  (vla-SetTextStyle IAcadTable acTitleRow "IGI Bold")
  (vla-SetTextStyle IAcadTable acHeaderRow "IGI Standard")
  (vla-SetTextStyle IAcadTable acDataRow "IGI Standard")

  (vla-SetTextHeight IAcadTable acTitleRow 2.4)
  (vla-SetTextHeight IAcadTable acHeaderRow 2.0)
  (vla-SetTextHeight IAcadTable acDataRow 2.0)

  (vla-SetRowHeight IAcadTable 0 7.0)
  (vla-SetRowHeight IAcadTable 1 5.0)

  (setq nCol 0)
  (repeat (length lstColWidths)
    (vla-SetColumnWidth IAcadTable nCol (abs (nth nCol lstColWidths)))
    (setq nCol (1+ nCol))
  ) ;_ end of repeat
  
  (setq nRow 0)
  (foreach lstTableRow lstTableData
    (setq nCol 0)
    (foreach strData lstTableRow
      (if strData
	(vla-SetText IAcadTable nRow nCol strData)
      ) ;_ end of if
      (setq nCol (1+ nCol))
    ) ;_ end of foreach
    (setq nRow (1+ nRow))
  ) ;_ end of foreach

  (if (not (nth 0 lstTableData))
    (progn
      (vla-put-TitleSuppressed IAcadTable :vlax-true)
      (vla-DeleteRows IAcadTable 0 1)
    ) ;_ end of progn
  ) ;_ end of if

  (igl-table-SetInteriorGridColor IAcadTable 252)

  (setq bWidthChgd nil)
  (setq nCol 0)
  (repeat (length lstColWidths)
    (if	(> (nth nCol lstColWidths) 0.0)
      (if (= (igl-table-AdjustColumnWidthToLengthOfText IAcadTable nCol) t)
	(setq bWidthChgd t)
      ) ;_ end of if
    ) ;_ end of if
    (setq nCol (1+ nCol))
  ) ;_ end of repeat

  (if (= bWidthChgd t)
    (progn
      (setq nRow 2)
      (if (= (vla-get-TitleSuppressed IAcadTable) :vlax-true)
	(setq nRow 1)
      ) ;_ end of if
      (repeat (- (vla-get-Rows IAcadTable) nRow)
	(vla-SetRowHeight IAcadTable nRow 4.0)
	(setq nRow (1+ nRow))
      ) ;_ end of repeat
    ) ;_ end of progn
  ) ;_ end of if

  IAcadTable
) ;_ end of defun


;;;=============================================================================
;;; Add a Wipeout to a Table
;;; Returns IAcadWipeout
(defun igl-table-AddWipeout (IAcadTable / entTable lstExtents pntLL pntUR nSpacing pntUL pntLR strCLayer entWipeout)
  (setq	entTable   (vlax-vla-object->ename IAcadTable)
	lstExtents (acet-ent-geomextents entTable)
	pntLL	   (nth 0 lstExtents)
	pntUR	   (nth 1 lstExtents)
  ) ;_ end of setq
  (if (= (vla-GetGridLineStyle IAcadTable 0 0 acHorzTop) acGridLineStyleDouble)
    (setq nSpacing (/ (abs (vla-GetGridDoubleLineSpacing IAcadTable 0 0 acHorzTop)) 4.0)
	  pntUR	   (acet-geom-vector-add pntUR (list nSpacing nSpacing 0.0))
	  pntLL	   (acet-geom-vector-add pntLL (list (* -1 nSpacing) (* -1 nSpacing) 0.0))
    ) ;_ end of setq
  ) ;_ end of if
  (setq	pntUL (list (nth 0 pntLL) (nth 1 pntUR) 0.0)
	pntLR (list (nth 0 pntUR) (nth 1 pntLL) 0.0)
  ) ;_ end of setq

  (setvar "CMDECHO" 0)

  (setq strCLayer (igl-Set-Layer "Wipeout"))
  (command "_.WIPEOUT" "_NONE" pntLL "_NONE" pntUL "_NONE" pntUR "_NONE" pntLR "")
  (setq entWipeout (entlast))
  (command "_.DRAWORDER" entWipeout "" "_UNDER" entTable "")
  (setvar "CLAYER" strCLayer)

  (acet-group-make-anon (list entTable entWipeout) "Table Wipeout")

  (vlax-ename->vla-object entWipeout)
) ;_ end of defun


;;;=============================================================================
;;; Adjust the column width so text doesn't wrap
;;; phanaem - 04-27-2012 10:40 AM
;;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/adjust-column-width-to-length-of-text/m-p/3434959
(defun igl-table-AdjustColumnWidthToLengthOfText (tb col / wid row val h lst)
  (setq	widOrig	(vla-GetColumnWidth tb col)					; start with the original width
	wid	widOrig
	row	0
  ) ;_ end of setq
  (if (= (vla-get-TitleSuppressed tb) :vlax-false)
    (setq row 1)								; skip the title
  ) ;_ end of if
  (repeat (vla-get-rows tb)
    (if	(setq val (vlax-invoke tb 'GetCellValue row col))
      (setq wid	(max wid
		     (+	(setq h (vlax-invoke tb 'GetCellTextHeight row col))
			(vlax-invoke tb 'GetMargin row col acCellMarginLeft)
			(vlax-invoke tb 'GetMargin row col acCellMarginRight)
			(- (caadr (setq	lst (textbox (list (cons 1
								 (if (numberp val)
								   (rtos val)
								   val
								 ) ;_ end of if
							   ) ;_ end of cons
							   (cons 40 h)
							   (cons 7 (vlax-invoke tb 'GetCellTextStyle row col))
						     ) ;_ end of list
					    ) ;_ end of textbox
				  ) ;_ end of setq
			   ) ;_ end of caadr
			   (caar lst)
			) ;_ end of -
		     ) ;_ end of +
		) ;_ end of max
      ) ;_ end of setq
    ) ;_ end of if
    (setq row (1+ row))
  ) ;_ end of repeat
  (vla-SetColumnWidth tb col wid)
  (/= wid widOrig)
) ;_ end of defun


;;;=============================================================================
;;; Adjust all the column widths so text doesn't wrap
;;; phanaem - 04-27-2012 10:40 AM
;;; https://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/adjust-column-width-to-length-of-text/m-p/3434959
(defun igl-table-AdjustColumnWidthsToLengthOfText (tb / col)
  (setq col 0)
  (repeat (vla-get-columns tb)
    (igl-table-AdjustColumnWidthToLengthOfText tb col)
    (setq col (1+ col))
  ) ;_ end of repeat
) ;_ end of defun


;;;=============================================================================
;;; End drawing the standard table
;;; Returns selection set of IAcadTable, IAcadLWPolyline & IAcadWipeout
(defun igl-table-EndStandard (ss addBorder)
  (if addBorder
    (progn
      (setq IAcadLWPolyline (igl-add-Border nil ss 1.0)
	    ss		    (ssadd (vlax-vla-object->ename IAcadLWPolyline) ss)
      ) ;_ end of setq
      (vla-put-Layer IAcadLWPolyline (vla-get-Layer (vlax-ename->vla-object (ssname ss 0))))
    ) ;_ end of progn
  ) ;_ end of if

  (setq	IAcadWipeout (igl-add-Wipeout ss)
	ss	     (ssadd (vlax-vla-object->ename IAcadWipeout) ss)
  ) ;_ end of setq

  (acet-group-make-anon (acet-ss-to-list ss) "Table Group")
  (igl-set-Grouping t)

  ss
) ;_ end of defun


;;;=============================================================================
;;; Sets the cell alignment for an entire table column
(defun igl-table-SetColumnAlignment (IAcadTable nCol nRowStart acAlignment / nRow)
  (setq nRow 0)
  (repeat (vla-get-Rows IAcadTable)
    (if	(>= nRow nRowStart)
      (progn
	(vla-SetCellAlignment IAcadTable nRow nCol acAlignment)
	(vla-SetMargin IAcadTable nRow nCol (+ acCellMarginLeft acCellMarginRight) 1.0)
      ) ;_ end of progn
    ) ;_ end of if
    (setq nRow (1+ nRow))
  ) ;_ end of repeat
) ;_ end of defun


;;;=============================================================================
;;; Sets a double border around the outside of a table
(defun igl-table-SetDoubleBorder (IAcadTable nSpacing / nRow nCol)
  (setq nRow (1- (vla-get-Rows IAcadTable)))
  (setq nCol 0)
  (repeat (vla-get-Columns IAcadTable)
    (vla-SetGridLineStyle IAcadTable 0 nCol acHorzTop acGridLineStyleDouble)
    (vla-SetGridDoubleLineSpacing IAcadTable 0 nCol acHorzTop nSpacing)

    (vla-SetGridLineStyle IAcadTable nRow nCol acHorzBottom acGridLineStyleDouble)
    (vla-SetGridDoubleLineSpacing IAcadTable nRow nCol acHorzBottom nSpacing)

    (setq nCol (1+ nCol))
  ) ;_ end of repeat

  (setq nRow 0)
  (setq nCol (1- (vla-get-Columns IAcadTable)))
  (repeat (vla-get-Rows IAcadTable)
    (vla-SetGridLineStyle IAcadTable nRow 0 acVertLeft acGridLineStyleDouble)
    (vla-SetGridDoubleLineSpacing IAcadTable nRow 0 acVertLeft nSpacing)

    (vla-SetGridLineStyle IAcadTable nRow nCol acVertRight acGridLineStyleDouble)
    (vla-SetGridDoubleLineSpacing IAcadTable nRow nCol acVertRight nSpacing)

    (setq nRow (1+ nRow))
  ) ;_ end of repeat
) ;_ end of defun


;;;=============================================================================
;;; Sets the color of the interior table grid lines
(defun igl-table-SetInteriorGridColor (IAcadTable nColorIndex / IAcadAcCmColor nRow nCol)
  (setq IAcadAcCmColor (igl-CreateAcCmColorIndex nColorIndex))
  (vla-SetGridColor
    IAcadTable
    (+ acHorzBottom acHorzInside acHorzTop acInvalidGridLine acVertInside acVertLeft acVertRight)
    (+ acDataRow acHeaderRow acTitleRow acUnknownRow)
    IAcadAcCmColor
  ) ;_ end of vla-SetGridColor

    (setq IAcadAcCmColor (igl-CreateAcCmColorIndex acByLayer))
    (setq nRow 0)
    (repeat (vla-get-Rows IAcadTable)
      (setq nCol 0)
      (repeat (vla-get-Columns IAcadTable)
	(if (= nRow 0)
	  (vla-SetGridColor2 IAcadTable nRow nCol acHorzTop IAcadAcCmColor)
	) ;_ end of if
	(if (= nRow (1- (vla-get-Rows IAcadTable)))
	  (vla-SetGridColor2 IAcadTable nRow nCol acHorzBottom IAcadAcCmColor)
	) ;_ end of if
	(if (= nCol 0)
	  (vla-SetGridColor2 IAcadTable nRow nCol acVertLeft IAcadAcCmColor)
	) ;_ end of if
	(if (= nCol (1- (vla-get-Columns IAcadTable)))
	  (vla-SetGridColor2 IAcadTable nRow nCol acVertRight IAcadAcCmColor)
	) ;_ end of if
	(setq nCol (1+ nCol))
      ) ;_ end of repeat
      (setq nRow (1+ nRow))
    ) ;_ end of repeat
) ;_ end of defun


;;;=============================================================================
;;; Select a dynamic block by name
;;; Returns IAcadBlockRef if found or nil if nothing selected
(defun igl-ui-dynblocksel (strName / bDoAgain ss IAcadBlockRef)
  (setq bDoAgain t)
  (while bDoAgain
    (setq ss (acet-ui-entsel (list (strcat "\nSelect " strName " block: ") nil nil nil '((0 . "INSERT")) t)))
    (if	(not ss)
      (setq bDoAgain nil)
      (progn
	(setq IAcadBlockRef (vlax-ename->vla-object (ssname ss 0)))
	(if (acet-str-equal (vla-get-EffectiveName IAcadBlockRef) strName)
	  (setq bDoAgain nil)
	) ;_ end of if
      ) ;_ end of progn
    ) ;_ end of if
  ) ;_ end of while

  IAcadBlockRef
) ;_ end of defun


;;;=============================================================================
;;; Select dynamic blocks by name
;;; Name can be a list of names separated by ;
;;; Returns selection set or nil if nothing selected
(defun igl-ui-dynblockssget (strName / ss lstEntNames ename IAcadBlockRef)
  (setq lstNames (acet-str-to-list ";" (strcase strName)))
  (setq ss (LM:ssget (strcat "\nSelect " (acet-str-replace ";" " or " strName) " blocks: ") (list (list (cons 0 "INSERT") (cons 410 (getvar "CTAB"))))))
  (foreach ename (acet-ss-to-list ss)
    (if	(and
	  (setq IAcadBlockRef (vlax-ename->vla-object ename))
	  (member (strcase (vla-get-EffectiveName IAcadBlockRef)) lstNames)
	) ;_ end of and
      (setq lstEntNames (append lstEntNames (list ename)))
    ) ;_ end of if
  ) ;_ end of foreach
  (acet-list-to-ss lstEntNames)
) ;_ end of defun


;;;=============================================================================
;;; Select an entity based on the filter
;;; Returns selection made or nil
(defun igl-ui-entsel (strPrompt filter / bDoAgain sel nErrNo)
  (setq bDoAgain t)
  (while bDoAgain
    (setvar "ERRNO" 0)
    (setq sel (entsel strPrompt))
    (setq nErrNo (getvar "ERRNO"))

    (cond ((or (= nErrNo 0)							; pick made
	       (= nErrNo 4)							; Chris is getting this on valid picks??? Invalid selection set
	   ) ;_ end of or
	   (if (and sel
		    (acet-elist-filter-match (entget (car sel)) filter)
	       ) ;_ end of and
	     (setq bDoAgain nil)
	     (prompt "\nObject was filtered out.")
	   ) ;_ end of if
	  )
	  ((= nErrNo 7) (prompt "\nNothing selected") (setq bDoAgain t))	; Object selection: pick failed
	  ((= nErrNo 52) (setq bDoAgain nil))					; enter pressed
	  (t (prompt (strcat "\nError number: " (itoa nErrNo))))
    ) ;_ end of cond
  ) ;_ end of while

  sel
) ;_ end of defun


;;;=============================================================================
;;; Allows the user to update existing text or place new text
;;; strLayer & acAttachPnt are optional
;;; Returns IAcadMText that was updated or placed
(defun igl-ui-UpdateOrPlaceText	(strTextType bAllowUpdate strText strLayer nHeight acAttachPnt / sel IAcadMText strOldLayer	pntOffScreen ss pntOnScreen)
  (if (= strTextType "")
    (setq strTextType " ")
    (setq strTextType (strcat " " strTextType " "))
  ) ;_ end of if

  (if (and bAllowUpdate
	   (setq sel (igl-ui-entsel (strcat "\nSelect" strTextType "text to update (Enter to place new text): ") '((0 . "MTEXT"))))
      ) ;_ end of and
    (progn
      (setq IAcadMText (vlax-ename->vla-object (car sel)))
      (igl-put-TextString IAcadMText strText)
    ) ;_ end of progn
    (progn
      (if strLayer
	(setq strOldLayer (igl-set-Layer strLayer))
      ) ;_ end of if
      (setq pntOffScreen (nth 0 (acet-geom-view-points)))
      (setq IAcadMText (igl-add-MText nil pntOffScreen 0.0 strText))
      (vla-put-Height IAcadMText (/ nHeight (getvar "CANNOSCALEVALUE")))
      (if acAttachPnt
	(vla-put-AttachmentPoint IAcadMText acAttachPnt)
      ) ;_ end of if
      (igl-put-InsertionPoint IAcadMText pntOffScreen)
      (if strLayer
	(igl-set-Layer strOldLayer)
      ) ;_ end of if

      (setq ss (ssadd (vlax-vla-object->ename IAcadMText)))
      (igl-ss-drag-move ss pntOffScreen (strcat "\nSpecify" strTextType "text location: "))
    ) ;_ end of progn
  ) ;_ end of if
  IAcadMText
) ;_ end of defun


;;;=============================================================================
;;; http://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/a-point-inside-triangle/td-p/820932
;;; igl-VECTOR-SIDE - Copyright 1998 Tony Tanzillo
;;;
;;; (igl-VECTOR-SIDE )
;;;
;;; Returns an integer code indicating position of 
;;; in relation to the directed vector whose endpoints are
;;; and .
;;;
;;; Result Meaning
;;; ---------------------------------------------------------
;;; -1 Point is to the right of vector.
;;; 0 Point is on (colinear with) vector
;;; 1 Point is to the left of vector.
;;;
;;;-----------------------------------------------------------------------------

(defun igl-VECTOR-SIDE (V1 V2 P / R)
  (setq	R (- (* (- (car V2) (car V1)) (- (cadr P) (cadr V1)))
	     (* (- (cadr V2) (cadr V1)) (- (car P) (car V1)))
	  ) ;_ end of -
  ) ;_ end of setq
  (cond	((igl-FZEROP R) 0)
	(T (fix (/ (abs R) R)))
  ) ;_ end of cond
) ;_ end of defun

(defun igl-FZEROP (N) (equal N 0.0 *FUZZ*))

(if (not *FUZZ*)
  (setq *FUZZ* 1e-10)
) ;_ end of if

;;;-----------------------------------------------------------------------------
;;; (igl-PointInTriangle? )
;;;
;;; Where is a list of three vertices
;;; of the triangle.

(defun igl-PointInTriangle? (pt triangle)
  (= (igl-VECTOR-SIDE (car triangle) (cadr triangle) pt)
     (igl-VECTOR-SIDE (cadr triangle) (caddr triangle) pt)
     (igl-VECTOR-SIDE (caddr triangle) (car triangle) pt)
  ) ;_ end of =
) ;_ end of defun

;;;-----------------------------------------------------------------------------

(defun igl-PointInOrOnTriangle? (pt triangle / vs1 vs2 vs3)
  (setq	vs1 (igl-VECTOR-SIDE (car triangle) (cadr triangle) pt)
	vs2 (igl-VECTOR-SIDE (cadr triangle) (caddr triangle) pt)
	vs3 (igl-VECTOR-SIDE (caddr triangle) (car triangle) pt)
  ) ;_ end of setq
  (or (= vs1 vs2 vs3)
      (= 0 vs1 vs2)
      (= 0 vs1 vs3)
      (= 0 vs2 vs3)
      (and (= 0 vs1) (= vs2 vs3))
      (and (= 0 vs2) (= vs1 vs3))
      (and (= 0 vs3) (= vs1 vs2))
  ) ;_ end of or
) ;_ end of defun


;;;=============================================================================
;;; Calculates the zoom for select, including the current view points
;;; Returns list of points if zoom is required, else nil if no zoom is needed
(defun igl-ZoomForSelect (bIncludeView lstPnts / lstViewPnts nViewDist)
  (if bIncludeView
    (setq lstViewPnts (acet-geom-view-points)
	  nViewDist   (distance (nth 0 lstViewPnts) (nth 1 lstViewPnts))
	  nViewDist   (* nViewDist 0.01)					; bring the points inwards by 1%
	  lstViewPnts (list (polar (nth 0 lstViewPnts) (angle (nth 0 lstViewPnts) (nth 1 lstViewPnts)) nViewDist)
			    (polar (nth 1 lstViewPnts) (angle (nth 1 lstViewPnts) (nth 0 lstViewPnts)) nViewDist)
		      ) ;_ end of list
    ) ;_ end of setq
  ) ;_ end of if

  (acet-geom-zoom-for-select (append lstViewPnts lstPnts))
) ;_ end of defun


;;;=============================================================================
;;; Zoom so that all the points in the list are visible
;;; Needed for (ssget) calls that may be offscreen
;;; bufferPercent ~ 2 is fairly good
(defun igl-ZoomPoints (pntsList bufferPercent / minX minY maxX maxY pnt buffer)
  (setq	minX (car (nth 0 pntsList))
	minY (cadr (nth 0 pntsList))
	maxX minX
	maxY minY
  ) ;_ end of setq

  (foreach pnt pntsList
    (setq maxX (max maxX (car pnt))
	  maxY (max maxY (cadr pnt))
	  minX (min minX (car pnt))
	  minY (min minY (cadr pnt))
    ) ;_ end of setq
  ) ;_ end of foreach

  (setq	buffer (* (- maxX minX) (/ bufferPercent 100.0))
	maxX   (+ maxX buffer)
	minX   (- minX buffer)
	buffer (* (- maxY minY) (/ bufferPercent 100.0))
	maxY   (+ maxY buffer)
	minY   (- minY buffer)
  ) ;_ end of setq

  (vla-ZoomWindow (vlax-get-acad-object) (igl-3d-point (list minX minY)) (igl-3d-point (list maxX maxY)))
) ;_ end of defun


;;;=============================================================================
;;; Block Name - Lee Mac
;;; http://forums.autodesk.com/t5/visual-lisp-autolisp-and-general/get-find-a-block-insert-by-its-block-name-using-vl-function-not/m-p/5243073/highlight/true#M325610
;;; Returns the true (effective) name of a supplied block reference
(defun LM:blockname (obj)
  (if (vlax-property-available-p obj 'effectivename)
    (defun LM:blockname (obj) (vla-get-effectivename obj))
    (defun LM:blockname (obj) (vla-get-name obj))
  ) ;_ end of if
  (LM:blockname obj)
) ;_ end of defun


;;;=============================================================================
;;; Bulge Centre  -  Lee Mac
;;; http://www.lee-mac.com/bulgeconversion.html
;;; p1 - start vertex
;;; p2 - end vertex
;;; b  - bulge
;;; Returns the centre of the arc described by the given bulge and vertices
(defun LM:bulgecentre (p1 p2 b)
  (polar p1
	 (+ (angle p1 p2) (- (/ pi 2) (* 2 (atan b))))
	 (/ (* (distance p1 p2) (1+ (* b b))) 4 b)
  ) ;_ end of polar
) ;_ end of defun


;;;=============================================================================
;;; Bulge Radius  -  Lee Mac
;;; http://www.lee-mac.com/bulgeconversion.html
;;; p1 - start vertex
;;; p2 - end vertex
;;; b  - bulge
;;; Returns the radius of the arc described by the given bulge and vertices
(defun LM:bulgeradius (p1 p2 b)
  (/ (* (distance p1 p2) (1+ (* b b))) 4 (abs b))
) ;_ end of defun


;;;=============================================================================
;;; CSV -> List  -  Lee Mac
;;; http://www.lee-mac.com/readcsv.html
;;; Parses a line from a CSV file into a list of cell values.
;;; str - [str] string read from CSV file
;;; sep - [str] CSV separator token
;;; pos - [int] initial position index (always zero)
(defun LM:csv->lst (str sep pos / s)
  (cond
    ((not (setq pos (vl-string-search sep str pos)))
     (if (wcmatch str "\"*\"")
       (list (LM:csv-replacequotes (substr str 2 (- (strlen str) 2))))
       (list str)
     ) ;_ end of if
    )
    ((or (wcmatch (setq s (substr str 1 pos)) "\"*[~\"]")
	 (and (wcmatch s "~*[~\"]*") (= 1 (logand 1 pos)))
     ) ;_ end of or
     (LM:csv->lst str sep (+ pos 2))
    )
    ((wcmatch s "\"*\"")
     (cons
       (LM:csv-replacequotes (substr str 2 (- pos 2)))
       (LM:csv->lst (substr str (+ pos 2)) sep 0)
     ) ;_ end of cons
    )
    ((cons s (LM:csv->lst (substr str (+ pos 2)) sep 0)))
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; csv-addquotes  -  Lee Mac
;;; http://www.lee-mac.com/writecsv.html
;;; Replaces single quotes with double quotes
(defun LM:csv-addquotes	(str sep / pos)
  (cond
    ((wcmatch str (strcat "*[`" sep "\"]*"))
     (setq pos 0)
     (while (setq pos (vl-string-position 34 str pos))
       (setq str (vl-string-subst "\"\"" "\"" str pos)
	     pos (+ pos 2)
       ) ;_ end of setq
     ) ;_ end of while
     (strcat "\"" str "\"")
    )
    (str)
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; csv-replacequotes  -  Lee Mac
;;; http://www.lee-mac.com/readcsv.html
;;; Replaces double quotes with single quotes
(defun LM:csv-replacequotes (str / pos)
  (setq pos 0)
  (while (setq pos (vl-string-search "\"\"" str pos))
    (setq str (vl-string-subst "\"" "\"\"" str pos)
	  pos (1+ pos)
    ) ;_ end of setq
  ) ;_ end of while
  str
) ;_ end of defun


;;;=============================================================================
;;; Get Dynamic Block Property Value  -  Lee Mac
;;; http://www.lee-mac.com/dynamicblockfunctions.html
;;; Returns the value of a Dynamic Block property (if present)
;;; blk - [vla] VLA Dynamic Block Reference object
;;; prp - [str] Dynamic Block property name (case-insensitive)
(defun LM:getdynpropvalue (blk prp)
  (setq prp (strcase prp))
  (vl-some '(lambda (x)
	      (if (= prp (strcase (vla-get-propertyname x)))
		(vlax-get x 'value)
	      ) ;_ end of if
	    ) ;_ end of lambda
	   (vlax-invoke blk 'getdynamicblockproperties)
  ) ;_ end of vl-some
) ;_ end of defun


;;;=============================================================================
;;; List Difference - Lee Mac, Copyright © 2011 - www.lee-mac.com
;;; http://www.lee-mac.com/listdifference.html.html
;;; Returns items appearing exclusively in one list but not another
(defun LM:ListDifference (l1 l2)
  (vl-remove-if '(lambda (x) (member x l2)) l1)
) ;_ end of defun


;;;=============================================================================
;;; List Intersection - Lee Mac, Copyright © 2011 - www.lee-mac.com
;;; http://www.lee-mac.com/listintersection.html
;;; Returns:  A list of all items common to both lists
(defun LM:ListIntersection (l1 l2)
  (vl-remove-if-not '(lambda (x) (member x l2)) l1)
) ;_ end of defun


;;;=============================================================================
;;; List -> 2D Point - © Lee Mac 2010
;;; http://www.cadtutor.net/forum/archive/index.php/t-51700.html
;;; Converts polyline coordinate list to list of points
;;; Returns list of points
(defun LM:lst->2DPoint (l)
  (if l
    (cons (list (car l) (cadr l)) (LM:lst->2DPoint (cddr l)))
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
(defun LM:lst->3DPoint (l)
  (if l
    (cons (list (car l) (cadr l) (caddr l)) (LM:lst->3DPoint (cdddr l)))
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; List -> CSV  -  Lee Mac
;;; http://www.lee-mac.com/writecsv.html
;;; Concatenates a row of cell values to be written to a CSV file.
;;; lst - [lst] list containing row of CSV cell values
;;; sep - [str] CSV separator token
(defun LM:lst->csv (lst sep)
  (if (cdr lst)
    (strcat (LM:csv-addquotes (car lst) sep) sep (LM:lst->csv (cdr lst) sep))
    (LM:csv-addquotes (car lst) sep)
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; List to String  -  Lee Mac
;;; http://www.lee-mac.com/listtostring.html
;;; Concatenates each string in a supplied list, separated by a given delimiter
;;; lst - [lst] List of strings to concatenate
;;; del - [str] Delimiter string to separate each item
(defun LM:lst->str (lst del / str)
  (setq str (car lst))
  (foreach itm (cdr lst) (setq str (strcat str del itm)))
  str
) ;_ end of defun


;;;=============================================================================
;;; Matrix x Matrix  -  Vladimir Nesterovsky
;;; Args: m,n - nxn matrices
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:mxm (m n)
  ((lambda (a) (mapcar '(lambda (r) (LM:mxv a r)) m)) (LM:trp n))
) ;_ end of defun


;;;=============================================================================
;;; Matrix x Vector  -  Vladimir Nesterovsky
;;; Args: m - nxn matrix, v - vector in R^n
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:mxv (m v)
  (mapcar '(lambda (r) (apply '+ (mapcar '* r v))) m)
) ;_ end of defun


;;;=============================================================================
;;; LM:PaperViewport2ModelPoints
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:PaperViewport2ModelPoints (entvpt / vpt ent lst a cen vpe ocs x)
  (setq vpt (entget entvpt))
  (if (setq ent (cdr (assoc 340 vpt)))
    (setq lst (LM:vpo_polyvertices ent))
    (setq cen (mapcar 'list
		      (cdr (assoc 10 vpt))
		      (list
			(/ (cdr (assoc 40 vpt)) 2.0)
			(/ (cdr (assoc 41 vpt)) 2.0)
		      ) ;_ end of list
	      ) ;_ end of mapcar
	  lst (mapcar
		'(lambda (a) (cons (mapcar 'apply a cen) '(42 . 0.0)))
		'((- -) (+ -) (+ +) (- +))
	      ) ;_ end of mapcar
    ) ;_ end of setq
  ) ;_ end of if
  (setq	vpe (cdr (assoc -1 vpt))
	ocs (cdr (assoc 16 vpt))
  ) ;_ end of setq
  (apply 'append
	 (mapcar '(lambda (x) (list (trans (LM:PCS2WCS (car x) vpe) 0 ocs))) lst)
  ) ;_ end of apply
) ;_ end of defun


;;;=============================================================================
;;; PCS2WCS (gile)
;;; Translates a PCS point to WCS based on the supplied Viewport
;;; (PCS2WCS pt vp) is the same as (trans (trans pt 3 2) 2 0) when vp is active
;;; pnt : PCS point
;;; ent : Viewport ename
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:PCS2WCS (pnt ent / ang enx mat nor scl)
  (setq	pnt (trans pnt 0 0)
	enx (entget ent)
	ang (- (cdr (assoc 51 enx)))
	nor (cdr (assoc 16 enx))
	scl (/ (cdr (assoc 45 enx)) (cdr (assoc 41 enx)))
	mat (LM:mxm
	      (mapcar (function (lambda (v) (trans v 0 nor t)))
		      '((1.0 0.0 0.0)
			(0.0 1.0 0.0)
			(0.0 0.0 1.0)
		       )
	      ) ;_ end of mapcar
	      (list
		(list (cos ang) (- (sin ang)) 0.0)
		(list (sin ang) (cos ang) 0.0)
		'(0.0 0.0 1.0)
	      ) ;_ end of list
	    ) ;_ end of LM:mxm
  ) ;_ end of setq
  (mapcar '+
	  (LM:mxv mat
	       (mapcar '+
		       (LM:vxs pnt scl)
		       (LM:vxs (cdr (assoc 10 enx)) (- scl))
		       (cdr (assoc 12 enx))
	       ) ;_ end of mapcar
	  ) ;_ end of LM:mxv
	  (cdr (assoc 17 enx))
  ) ;_ end of mapcar
) ;_ end of defun


;;;=============================================================================
;;; Read CSV  -  Lee Mac
;;; http://www.lee-mac.com/readcsv.html
;;; Parses a CSV file into a matrix list of cell values.
;;; csv - [str] filename of CSV file to read
(defun LM:readcsv (csv / des lst sep str)
  (if (setq des (open csv "r"))
    (progn
      (setq sep	(cond ((vl-registry-read "HKEY_CURRENT_USER\\Control Panel\\International" "sList"))
		      (",")
		) ;_ end of cond
      ) ;_ end of setq
      (while (setq str (read-line des))
	(setq lst (cons (LM:csv->lst str sep 0) lst))
      ) ;_ end of while
      (close des)
    ) ;_ end of progn
  ) ;_ end of if
  (reverse lst)
) ;_ end of defun


;;;=============================================================================
;;; Set Dynamic Block Property Value  -  Lee Mac
;;; http://www.lee-mac.com/dynamicblockfunctions.html
;;; Modifies the value of a Dynamic Block property (if present)
;;; blk - [vla] VLA Dynamic Block Reference object
;;; prp - [str] Dynamic Block property name (case-insensitive)
;;; val - [any] New value for property
;;; Returns: [any] New value if successful, else nil
(defun LM:setdynpropvalue (blk prp val)
  (setq prp (strcase prp))
  (vl-some
    '(lambda (x)
       (if (= prp (strcase (vla-get-propertyname x)))
	 (progn
	   (vla-put-value x (vlax-make-variant val (vlax-variant-type (vla-get-value x))))
	   (cond (val)
		 (t)
	   ) ;_ end of cond
	 ) ;_ end of progn
       ) ;_ end of if
     ) ;_ end of lambda
    (vlax-invoke blk 'getdynamicblockproperties)
  ) ;_ end of vl-some
) ;_ end of defun


;;;=============================================================================
;;; ssget  -  Lee Mac
;;; A wrapper for the ssget function to permit the use of a custom selection prompt
;;; msg - [str] selection prompt
;;; arg - [lst] list of ssget arguments
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:ssget	(msg arg / sel)
  (princ msg)
  (setvar 'nomutt 1)
  (setq sel (vl-catch-all-apply 'ssget arg))
  (setvar 'nomutt 0)
  (if (not (vl-catch-all-error-p sel))
    sel
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Title Case - Lee Mac
;;; Returns the supplied string converted to Title Case
;;; http://www.lee-mac.com/textcasefunctions.html
(defun LM:TitleCase (s)
  (vl-list->string
    (mapcar
      (function
	(lambda	(a b c)
	  (if (= 32 a)
	    b
	    c
	  ) ;_ end of if
	) ;_ end of lambda
      ) ;_ end of function
      (cons 32 (vl-string->list s))
      (vl-string->list (strcase s))
      (vl-string->list (strcase s t))
    ) ;_ end of mapcar
  ) ;_ end of vl-list->string
) ;_ end of defun


;;;=============================================================================
;;; Matrix Transpose  -  Doug Wilson
;;; Args: m - nxn matrix
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:trp (m)
  (apply 'mapcar (cons 'list m))
) ;_ end of defun


;;;=============================================================================
;;; http://www.lee-mac.com/unformatstring.html
;;;-------------------=={ UnFormat String }==------------------;;
;;;                                                            ;;
;;;  Returns a string with all MText formatting codes removed. ;;
;;;------------------------------------------------------------;;
;;;  Author: Lee Mac, Copyright © 2011 - www.lee-mac.com       ;;
;;;------------------------------------------------------------;;
;;;  Arguments:                                                ;;
;;;  str - String to Process                                   ;;
;;;  mtx - MText Flag (T if string is for use in MText)        ;;
;;;------------------------------------------------------------;;
;;;  Returns:  String with formatting codes removed            ;;
;;;------------------------------------------------------------;;
(defun LM:UnFormat (str mtx / _replace rx)
  (defun _replace (new old str)
    (vlax-put-property rx 'pattern old)
    (vlax-invoke rx 'replace str new)
  ) ;_ end of defun
  (if (setq rx (vlax-get-or-create-object "VBScript.RegExp"))
    (progn
      (setq str
	     (vl-catch-all-apply
	       (function
		 (lambda ()
		   (vlax-put-property rx 'global actrue)
		   (vlax-put-property rx 'multiline actrue)
		   (vlax-put-property rx 'ignorecase acfalse)
		   (foreach pair
				 '(
				   ("\032" . "\\\\\\\\")
				   (" " . "\\\\P|\\n|\\t")
				   ("$1" . "\\\\(\\\\[ACcFfHLlOopQTW])|\\\\[ACcFfHLlOopQTW][^\\\\;]*;|\\\\[ACcFfHLlOopQTW]")
				   ("$1$2/$3" . "([^\\\\])\\\\S([^;]*)[/#\\^]([^;]*);")
				   ("$1$2" . "\\\\(\\\\S)|[\\\\](})|}")
				   ("$1" . "[\\\\]({)|{")
				  )
		     (setq str (_replace (car pair) (cdr pair) str))
		   ) ;_ end of foreach
		   (if mtx
		     (_replace "\\\\" "\032" (_replace "\\$1$2$3" "(\\\\[ACcFfHLlOoPpQSTW])|({)|(})" str))
		     (_replace "\\" "\032" str)
		   ) ;_ end of if
		 ) ;_ end of lambda
	       ) ;_ end of function
	     ) ;_ end of vl-catch-all-apply
      ) ;_ end of setq
      (vlax-release-object rx)
      (if (null (vl-catch-all-error-p str))
	str
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Takes a viewport's polyline and returns vertex info
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:vpo_polyvertices (ent)
  (apply '(lambda (foo bar) (foo bar))
	 (if (= "LWPOLYLINE" (cdr (assoc 0 (entget ent))))
	   (list
	     (lambda (enx)
	       (if (setq enx (member (assoc 10 enx) enx))
		 (cons (cons (cdr (assoc 10 enx)) (assoc 42 enx)) (foo (cdr enx)))
	       ) ;_ end of if
	     ) ;_ end of lambda
	     (entget ent)
	   ) ;_ end of list
	   (list
	     (lambda (ent / enx)
	       (if (= "VERTEX" (cdr (assoc 0 (setq enx (entget ent)))))
		 (cons (cons (cdr (assoc 10 enx)) (assoc 42 enx)) (foo (entnext ent)))
	       ) ;_ end of if
	     ) ;_ end of lambda
	     (entnext ent)
	   ) ;_ end of list
	 ) ;_ end of if
  ) ;_ end of apply
) ;_ end of defun


;;;=============================================================================
;;; Vector x Scalar  -  Lee Mac
;;; Args: v - vector in R^n, s - real scalar
;;; http://www.lee-mac.com/vpoutline.html
(defun LM:vxs (v s)
  (mapcar '(lambda (n) (* n s)) v)
) ;_ end of defun


;;;=============================================================================
;;; Write CSV  -  Lee Mac
;;; http://www.lee-mac.com/writecsv.html
;;; Writes a matrix list of cell values to a CSV file.
;;; lst - [lst] list of lists, sublist is row of cell values
;;; csv - [str] filename of CSV file to write
;;; Returns T if successful, else nil
(defun LM:writecsv (lst csv / des sep)
  (if (setq des (open csv "w"))
    (progn
      (setq sep	(cond ((vl-registry-read "HKEY_CURRENT_USER\\Control Panel\\International" "sList"))
		      (",")
		) ;_ end of cond
      ) ;_ end of setq
      (foreach row lst (write-line (LM:lst->csv row sep) des))
      (close des)
      t
    ) ;_ end of progn
  ) ;_ end of if
) ;_ end of defun


;;;=============================================================================
;;; Mask Entity  -  Lee Mac
;;; http://www.lee-mac.com/mask.html
(defun mask:maskentity (ent msk off trn col / enx typ)
  (setq	enx (entget ent)
	typ (cdr (assoc 0 enx))
  ) ;_ end of setq
  (cond
    ((= "MTEXT" typ)
     (if msk
       (entmod
	 (append (vl-remove-if '(lambda (x) (member (car x) '(45 63 90 421 431 441))) enx)
		 (if trn
		   '((90 . 3) (63 . 256))
		   (cons '(90 . 1) (mapcar '(lambda (x) (cons (1+ (car x)) (cdr x))) col))
		 ) ;_ end of if
		 (list (cons 45 off) '(441 . 0))
	 ) ;_ end of append
       ) ;_ end of entmod
       (vla-put-backgroundfill (vlax-ename->vla-object (cdr (assoc -1 enx))) :vlax-false)
     ) ;_ end of if
    )
  ) ;_ end of cond
) ;_ end of defun


;;;=============================================================================
;;; -- Function MeDeleteGroup
;;; Deletes a group by name.
;;; Copyright:
;;;   ©2000 MENZI ENGINEERING GmbH, Switzerland
;;; Arguments [Type]:
;;;   Nme = Group name [STR]
;;; Return [Type]:
;;;   > Null
;;; Notes:
;;;   - None
;;; http://www.menziengineering.ch/Downloads/Download.htm#14
(defun MeDeleteGroup (Nme)
  (or Gb:AcO (setq Gb:AcO (vlax-get-acad-object)))
  (or Gb:AcD (setq Gb:AcD (vla-get-activedocument Gb:AcO)))
  (vl-catch-all-apply
    '(lambda ()
       (vla-delete
	 (vla-item
	   (vla-get-groups Gb:AcD)
	   Nme
	 ) ;_ end of vla-item
       ) ;_ end of vla-delete
     ) ;_ end of lambda
  ) ;_ end of vl-catch-all-apply
  (princ)
) ;_ end of defun


;;;=============================================================================
;;; -- Function MeGetAtts
;;; Reads all attribute values from a block.
;;; Copyright:
;;;   ©2000 MENZI ENGINEERING GmbH, Switzerland
;;; Arguments [Type]:
;;;   Obj = Object [VLA-OBJECT]
;;; Return [Type]:
;;;   > Dotted pair list '(("Tag1" . "Val1")...) [LIST]
;;; Notes:
;;;   - None
;;; http://www.menziengineering.ch/Downloads/Download.htm#2
(defun MeGetAtts (Obj)
  (mapcar
    '(lambda (Att)
       (cons (vla-get-TagString Att)
	     (vla-get-TextString Att)
       ) ;_ end of cons
     ) ;_ end of lambda
    (vlax-invoke Obj 'GetAttributes)
  ) ;_ end of mapcar
) ;_ end of defun


;;;=============================================================================
;;; -- Function MeGetGroupNames
;;; Returns a list of all Group name(s) of the object.
;;; Copyright:
;;;   ©2001 MENZI ENGINEERING GmbH, Switzerland
;;; Arguments [Type]:
;;;   Obj = Object [VLA-OBJECT]
;;; Return [Type]:
;;;   > Group name(s) [LIST]
;;; Notes:
;;;   - None
;;; http://www.menziengineering.ch/Downloads/Download.htm#15
(defun MeGetGroupNames (Obj / Cur_ID NmeLst)
  (or Gb:AcO (setq Gb:AcO (vlax-get-acad-object)))
  (or Gb:AcD (setq Gb:AcD (vla-get-activedocument Gb:AcO)))
  (setq Cur_ID (vla-get-ObjectID Obj))
  (vlax-for Grp	(vla-get-Groups Gb:AcD)
    (vlax-for Ent Grp
      (if (equal (vla-get-ObjectID Ent) Cur_ID)
	(setq NmeLst (cons (vla-get-Name Grp) NmeLst))
      ) ;_ end of if
      (vlax-release-object Ent)
    ) ;_ end of vlax-for
    (vlax-release-object Grp)
  ) ;_ end of vlax-for
  (reverse NmeLst)
) ;_ end of defun


;;;=============================================================================
;;; The angle between a local UCS and WCS
;;; https://www.theswamp.org/index.php?topic=7524.0
(defun MeGetUcsAngle ()
  (angle
    (trans '(0.0 0.0 0.0) 1 0)
    (trans '(1.0 0.0 0.0) 1 0)
  ) ;_ end of angle
) ;_ end of defun


;;;=============================================================================
;;; -- Function MeSetAtts
;;; Sets attribute values to block.
;;; Copyright:
;;;   ©2000 MENZI ENGINEERING GmbH, Switzerland
;;; Arguments [Type]:
;;;   Obj = Object [VLA-OBJECT]
;;;   Lst = Dotted pair list '(("Tag1" . "Val1")...) [LIST]
;;; Return [Type]:
;;;   > Null
;;; Notes:
;;;   - None
;;; http://www.menziengineering.ch/Downloads/Download.htm#3
(defun MeSetAtts (Obj Lst / AttVal)
  (mapcar
    '(lambda (Att)
       (if (setq AttVal (cdr (assoc (vla-get-TagString Att) Lst)))
	 (vla-put-TextString Att AttVal)
       ) ;_ end of if
     ) ;_ end of lambda
    (vlax-invoke Obj 'GetAttributes)
  ) ;_ end of mapcar
  (vla-update Obj)
  (princ)
) ;_ end of defun


;;;=============================================================================
;;; Increment Alpha  -  Lee Mac
;;; http://lee-mac.com/numinc.html
(defun numinc:incrementalpha (str inc / _incrementalpha a)
  (defun _incrementalpha (a b / c d e)
    (cond
      ((cond
	 ((< 47 (setq c (car a)) 58)
	  (setq	d 48
		e 10
	  ) ;_ end of setq
	 )
	 ((< 64 c 91)
	  (setq	d 65
		e 26
	  ) ;_ end of setq
	 )
	 ((< 96 c 123)
	  (setq	d 97
		e 26
	  ) ;_ end of setq
	 )
       ) ;_ end of cond
       (setq c (+ (- c d) b)
	     b (/ c e)
       ) ;_ end of setq
       (cons (+ d (rem c e))
	     (if (zerop b)
	       (cdr a)
	       (if (cdr a)
		 (_incrementalpha (cdr a) b)
		 (_incrementalpha
		   (list d)
		   (if (= 10 e)
		     b
		     (1- b)
		   ) ;_ end of if
		 ) ;_ end of _incrementalpha
	       ) ;_ end of if
	     ) ;_ end of if
       ) ;_ end of cons
      )
      ((cons c
	     (if (cdr a)
	       (_incrementalpha (cdr a) b)
	       (_incrementalpha (list 65) (1- b))
	     ) ;_ end of if
       ) ;_ end of cons
      )
    ) ;_ end of cond
  ) ;_ end of defun

  (vl-list->string
    (reverse
      (if (setq a (reverse (vl-string->list str)))
	(_incrementalpha a inc)
	(_incrementalpha '(65) (1- inc))
      ) ;_ end of if
    ) ;_ end of reverse
  ) ;_ end of vl-list->string
) ;_ end of defun


;;;=============================================================================
;;; Returns the tangent of an angle
(if (not tan)
  (defun tan (x)
    (/ (sin x) (cos x))
  ) ;_ end of defun
) ;_ end of if


;;;=============================================================================

(setq INTEGRATED_GEOMATICS_LIBRARY_LOADED t)
(princ)
