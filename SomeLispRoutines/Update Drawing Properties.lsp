;;;=============================================================================
;;; Update Drawing Properties - 2018-03-14
;;; by Don Grout - don@dgsoftware.ca - 403-660-5542
;;;=============================================================================

(prompt "\nLoading... Update Drawing Properties")
(vl-load-com)
(if (not INTEGRATED_GEOMATICS_LIBRARY_LOADED) (if (not (load "O:/IGI/Cad Support/Visual LISP Development/Integrated Geomatics Library.lsp" nil)) (load "Integrated Geomatics Library.lsp")))
(if (not PRW_QUARTER_DATA) (if (not (load "O:/IGI/Cad Support/Visual LISP Development/Pipeline Right-of-Way.lsp" nil)) (load "Pipeline Right-of-Way.lsp")))


;;;=============================================================================
;;; Main command
(defun c:udp (/ pnt strSurface strBottom strCounty)
  (setvar "CMDECHO" 0)
  (setvar "TILEMODE" 1)

  (if (not PRW_QUARTER_DATA)
    (setq PRW_QUARTER_DATA (prw-get-quarter-data "ATS Labels Quarter"))		; can be global because data doesn't change and slow to get
  ) ;_ end of if
  (if (not PRW_QUARTER_DATA)
    (igl-alert-exit "No ATS Quarter Labels were found")
  ) ;_ end of if

  (if (not UDP_LEGAL_DATA)
    (setq UDP_LEGAL_DATA (prw-get-quarter-data "LSD-Lines & Labels"))		; can be global because data doesn't change and slow to get
  ) ;_ end of if

  (if (and
	(setq pnt (getpoint "\nSpecify surface location: "))
	(setq strSurface (udp-get-data pnt))

	(setq pnt (getpoint "\nSpecify bottom hole location: "))
	(setq strBottom (udp-get-data pnt))
      ) ;_ end of and
    (progn
      (udp-fill-props "Sur" strSurface)
      (udp-fill-props "BH" strBottom)
      (setq strSurface (acet-str-replace "~" "-" strSurface)
	    strBottom  (acet-str-replace "~" "-" strBottom)
	    strCounty  (udp-get-county)
      ) ;_ end of setq
      (udp-set-county-prop strCounty)
      (alert (strcat "Drawing properties updated to:\n\nSurface: " strSurface "\n\nBottom: " strBottom "\n\nCounty: " strCounty))
    ) ;_ end of progn
  ) ;_ end of if

  (princ)
) ;_ end of defun


;;;=============================================================================
;;; Get the data for the point
;;; Returns string of data
(defun udp-get-data (pnt / strQuarter strLegal)
  (setq	strQuarter (prw-find-closest-quarter PRW_QUARTER_DATA pnt)
	strLegal   (prw-find-closest-quarter UDP_LEGAL_DATA pnt)
  ) ;_ end of setq

  (if (= strLegal "")
    (setq strLegal "LS ~")
  ) ;_ end of if

  (strcat strQuarter " " strLegal)
) ;_ end of defun


;;;=============================================================================
;;; Fill in the drawing props
(defun udp-fill-props (strType strData / lstData IAcadSummaryInfo)
  (setq	lstData	(acet-str-to-list " " (acet-str-replace "~" "-" (acet-str-replace "-" " " strData)))
	IAcadSummaryInfo (vla-get-SummaryInfo (vla-get-ActiveDocument (vlax-get-Acad-Object)))
  ) ;_ end of setq
  (vla-SetCustomByKey IAcadSummaryInfo (strcat strType " Sec") (nth 3 lstData))
  (vla-SetCustomByKey IAcadSummaryInfo (strcat strType " Twp") (nth 4 lstData))
  (vla-SetCustomByKey IAcadSummaryInfo (strcat strType " Rge") (nth 5 lstData))
  (vla-SetCustomByKey IAcadSummaryInfo "Mer" (nth 6 lstData))
  (vla-SetCustomByKey IAcadSummaryInfo (strcat strType " LS") (nth 8 lstData))
) ;_ end of defun


;;;=============================================================================
;;; Set the county property
(defun udp-set-county-prop (strCounty / IAcadSummaryInfo)
  (setq IAcadSummaryInfo (vla-get-SummaryInfo (vla-get-ActiveDocument (vlax-get-Acad-Object))))
  (vla-SetCustomByKey IAcadSummaryInfo "County" strCounty)
) ;_ end of defun


;;;=============================================================================
;;; Get the county according to the xml files
;;; Returns the county string
(defun udp-get-county (/ lstCounties strFolder strXmlFileName strCounty)
  (setq lstCounties nil)

  (setq strFolder (strcat (getvar "DWGPREFIX") "Job Info\\Titles\\"))
  (foreach strXmlFileName (vl-directory-files strFolder "*.xml" 1)
    (setq strXmlFileName (strcat strFolder strXmlFileName))

    (if	(setq strCounty (udp-get-county-from-plsr strXmlFileName))
      (setq lstCounties (append lstCounties (list strCounty)))
    ) ;_ end of if

    (if	(setq strCounty (udp-get-counties-from-freehold strXmlFileName))
      (setq lstCounties (append lstCounties strCounty))
    ) ;_ end of if
  ) ;_ end of foreach

  (if (/= lstCounties nil)
    (setq lstCounties (acad_strlsort lstCounties)
	  lstCounties (acet-list-remove-adjacent-dups lstCounties)
    ) ;_ end of setq
  ) ;_ end of if

  (setq strCounty "")
  (if (/= lstCounties nil)
    (progn
      (if (= (length lstCounties) 1)
	(setq strCounty (nth 0 lstCounties))
	(progn
	  (setq strCounty (dos_listbox "Update Drawing Properties" "Select county" lstCounties))
	  (if (= strCounty nil)
	    (setq strCounty "")
	  ) ;_ end of if
	) ;_ end of progn
      ) ;_ end of if
    ) ;_ end of progn
  ) ;_ end of if

  strCounty
) ;_ end of defun


;;;=============================================================================
;;; Get the county according to the plsr xml file
;;; if Name equals "MUNICIPAL DISTRICT" and AreaName contains "COUNTY" use AreaName
;;; if Name equals "MUNICIPAL DISTRICT" and AreaName doesn't contain "COUNTY" use Name AreaName
;;; if Name equals "SPECIALIZED MUNICIPALITY" use AreaName
;;; Returns the county string or nil if not found
(defun udp-get-county-from-plsr (strXmlFileName / lstReportData lstGeoAdminAreas strCounty lstNameAreaName)
  (setq strCounty nil)

  (if (and
	(setq lstReportData (plsReportData_Load strXmlFileName))
	(setq lstGeoAdminAreas (udp-get-geo-admin-areas lstReportData))
      ) ;_ end of and
    (progn
      (if (and (null strCounty) (setq lstNameAreaName (assoc "MUNICIPAL DISTRICT" lstGeoAdminAreas)))
	(if (wcmatch (strcase (nth 1 lstNameAreaName)) "*COUNTY*")
	  (setq strCounty (nth 1 lstNameAreaName))
	  (setq strCounty (strcat (nth 0 lstNameAreaName) " " (nth 1 lstNameAreaName)))
	) ;_ end of if
      ) ;_ end of if
      (if (and (null strCounty) (setq lstNameAreaName (assoc "SPECIALIZED MUNICIPALITY" lstGeoAdminAreas)))
	(setq strCounty (nth 1 lstNameAreaName))
      ) ;_ end of if
      (if (and (null strCounty) (setq lstNameAreaName (assoc "COUNTY" lstGeoAdminAreas)))
	(setq strCounty (nth 1 lstNameAreaName))
      ) ;_ end of if

      (if (null strCounty)
	(igl-alert-exit "No GeoAdminArea for COUNTY found in PLSR file")
      ) ;_ end of if

      (setq strCounty (acet-str-replace "." "" strCounty)
	    strCounty (LM:TitleCase strCounty)
      ) ;_ end of setq
    ) ;_ end of progn
  ) ;_ end of if

  strCounty
) ;_ end of defun


;;;=============================================================================
;;; Searches for the GeoAdminArea
;;; Returns list of Name & AreaName
(defun udp-get-geo-admin-areas (lstReportData / lstGeoAdminArea strName strAreaName lstGeoAdminAreas)
  (foreach lstGeoAdminArea (cdr (assoc "GeoAdminAreas" lstReportData))
    (setq strName	   (cdr (assoc "Name" lstGeoAdminArea))
	  strAreaName	   (cdr (assoc "AreaName" lstGeoAdminArea))
	  lstGeoAdminAreas (append lstGeoAdminAreas (list (list strName strAreaName)))
    ) ;_ end of setq
  ) ;_ end of foreach

  lstGeoAdminAreas
) ;_ end of defun


;;;=============================================================================
;;; Get the county according to the freehold xml file
;;; Returns list of counties or nil if not found
(defun udp-get-counties-from-freehold (strXmlFileName / lstFreeholdData lstTitleData lstTitle strCounty lstCounties)
  (if (and
	(setq lstFreeholdData (fhProductTitleResult_Load strXmlFileName))
	(setq lstTitleData (cdr (assoc "TitleData" lstFreeholdData)))
      ) ;_ end of and
    (progn
      (foreach lstTitle	lstTitleData
	(setq strCounty	(cdr (assoc "MunicipalityName" lstTitle))
	      strCounty	(acet-str-replace "." "" strCounty)
	      strCounty	(LM:TitleCase strCounty)

	      lstCounties (append lstCounties (list strCounty))
	) ;_ end of setq
      ) ;_ end of foreach
    ) ;_ end of progn
  ) ;_ end of if

  lstCounties
) ;_ end of defun


;;;=============================================================================
;;; STILL USED BY OTHER COMMANDS!!!
;;; Get the first PLSR file else prompt for a file
(defun udp-get-plsr-file (/ strFolder lstFiles strXmlFileName)
  (setq strFolder (strcat (getvar "DWGPREFIX") "Job Info\\Titles\\"))
  (setq lstFiles (vl-directory-files strFolder "*.xml" 1))
  (if (= (length lstFiles) 1)
    (setq strXmlFileName (strcat strFolder (nth 0 lstFiles)))
    (setq strXmlFileName (getfiled "Open Public Land Standing Report" strFolder "xml" 0))
  ) ;_ end of if
  strXmlFileName
) ;_ end of defun


;;;=============================================================================
;;; Load the Freehold.xml file
;;; Returns list of data
(defun fhProductTitleResult_Load (strXmlFileName / IXMLDOMDoc lstFile xmlTitleDataNode)
  (import-msxml)
  (setq IXMLDOMDoc (vla-getInterfaceObject (vlax-get-acad-object) "MSXML.DOMDocument"))
  (xml-load IXMLDOMDoc strXmlFileName)

  (setq lstFile nil)
  (if (setq xmlTitleDataNode (xml-selectSingleNode IXMLDOMDoc "//ProductTitleResult/TitleData"))
    (progn
      (setq lstFile (list
		      (cons "OrderNumber" (XmlEx-GetText IXMLDOMDoc "//ProductTitleResult/Order/OrderNumber"))
		      (cons "TitleData" (fhTitleData_Load xmlTitleDataNode))
		    ) ;_ end of list
      ) ;_ end of setq
    ) ;_ end of progn
  ) ;_ end of if

  (vlax-release-object IXMLDOMDoc)

  lstFile
) ;_ end of defun

;;;=============================================================================

(defun fhTitleData_Load (xmlNode / lstData IXMLDOMSelection xmlSubNode)
  (setq lstData nil)
  (if xmlNode
    (progn
      (setq IXMLDOMSelection (xml-selectNodes xmlNode "Title"))
      (while (setq xmlSubNode (xml-nextNode IXMLDOMSelection))
	(setq lstData (append lstData (list (fhTitle_Load xmlSubNode))))
      ) ;_ end of while
    ) ;_ end of progn
  ) ;_ end of if
  lstData
) ;_ end of defun

;;;=============================================================================

(defun fhTitle_Load (xmlNode)
  (list	(cons "EffectiveDateTime" (XmlEx-GetAttribute xmlNode nil "EffectiveDateTime"))
	(cons "LastChangeDate" (XmlEx-GetAttribute xmlNode nil "LastChangeDate"))
	(cons "TitleNumber" (XmlEx-GetText xmlNode "TitleNumber"))
	(cons "FormattedTitleNumber" (XmlEx-GetText xmlNode "FormattedTitleNumber"))
	(cons "Type" (XmlEx-GetText xmlNode "Type"))
	(cons "RightsType" (XmlEx-GetText xmlNode "RightsType"))
	(cons "Consolidated" (XmlEx-GetText xmlNode "Consolidated"))
	(cons "CreateDate" (XmlEx-GetText xmlNode "CreateDate"))
	(cons "Estate" (XmlEx-GetText xmlNode "Estate"))
	(cons "MunicipalityCode" (XmlEx-GetText xmlNode "Municipality/Code"))
	(cons "MunicipalityName" (XmlEx-GetText xmlNode "Municipality/Name"))
  ) ;_ end of list
) ;_ end of defun


;;;=============================================================================

(prompt "... C:UDP")
(princ)
